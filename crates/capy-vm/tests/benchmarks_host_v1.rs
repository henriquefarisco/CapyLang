use std::cell::RefCell;
use std::collections::BTreeMap;

use capy_emitter::emit_with_abi;
use capy_parser::parse_source;
use capy_vm::{HostAdapter, HostResult, Value, Vm};

thread_local! {
    static FS_FILES: RefCell<BTreeMap<String, String>> = const { RefCell::new(BTreeMap::new()) };
    static CFG_KEYS: RefCell<BTreeMap<String, String>> = const { RefCell::new(BTreeMap::new()) };
    static NEXT_WIN: RefCell<i64> = const { RefCell::new(1) };
    static LAST_FRAME_CHECKSUM: RefCell<i64> = const { RefCell::new(0) };
    static DRAW_OPS: RefCell<u64> = const { RefCell::new(0) };
}

fn reset_mock_state() {
    FS_FILES.with(|f| f.borrow_mut().clear());
    CFG_KEYS.with(|c| c.borrow_mut().clear());
    NEXT_WIN.with(|w| *w.borrow_mut() = 1);
    LAST_FRAME_CHECKSUM.with(|c| *c.borrow_mut() = 0);
    DRAW_OPS.with(|d| *d.borrow_mut() = 0);
}

fn validate_sandbox_path(path: &str) -> Result<(), &'static str> {
    if path.is_empty()
        || path.starts_with('/')
        || path.contains("..")
        || path.contains('\\')
        || path.len() > 64
    {
        return Err("H0001: sandbox path denied");
    }
    Ok(())
}

fn host_gfx_open(args: &[Value]) -> HostResult {
    if args.len() != 3 {
        return Err("H0001: gfx2d::open arity");
    }
    DRAW_OPS.with(|d| *d.borrow_mut() += 1);
    let handle = NEXT_WIN.with(|w| {
        let mut guard = w.borrow_mut();
        let cur = *guard;
        *guard += 1;
        cur
    });
    Ok(Value::Int(handle))
}

fn host_gfx_noop_draw(_args: &[Value]) -> HostResult {
    DRAW_OPS.with(|d| *d.borrow_mut() += 1);
    Ok(Value::None)
}

fn host_input_replay_step(args: &[Value]) -> HostResult {
    let frame = match args.first() {
        Some(Value::Int(f)) => *f,
        _ => return Err("H0001: replay_step expects frame Int"),
    };
    let action = match frame % 9 {
        0 => 1,
        2 => 2,
        4 => 3,
        6 => 4,
        _ => 0,
    };
    Ok(Value::Int(action))
}

fn host_audio_tone(_args: &[Value]) -> HostResult {
    Ok(Value::None)
}

fn host_metrics_begin(_args: &[Value]) -> HostResult {
    Ok(Value::None)
}

fn host_metrics_end(args: &[Value]) -> HostResult {
    if let Some(Value::Int(chk)) = args.first() {
        LAST_FRAME_CHECKSUM.with(|c| *c.borrow_mut() = *chk);
    }
    Ok(Value::None)
}

fn host_fs_write_text(args: &[Value]) -> HostResult {
    match (args.first(), args.get(1)) {
        (Some(Value::Str(path)), Some(Value::Str(body))) => {
            validate_sandbox_path(path)?;
            FS_FILES.with(|f| f.borrow_mut().insert(path.clone(), body.clone()));
            Ok(Value::Bool(true))
        }
        _ => Err("H0001: fs::write_text bad args"),
    }
}

fn host_fs_read_text(args: &[Value]) -> HostResult {
    match args.first() {
        Some(Value::Str(path)) => {
            validate_sandbox_path(path)?;
            let val = FS_FILES.with(|f| f.borrow().get(path).cloned().unwrap_or_default());
            Ok(Value::Str(val))
        }
        _ => Err("H0001: fs::read_text bad args"),
    }
}

fn host_config_set(args: &[Value]) -> HostResult {
    match (args.first(), args.get(1)) {
        (Some(Value::Str(k)), Some(Value::Str(v))) => {
            CFG_KEYS.with(|c| c.borrow_mut().insert(k.clone(), v.clone()));
            Ok(Value::None)
        }
        _ => Err("H0001: config::set bad args"),
    }
}

fn host_config_get(args: &[Value]) -> HostResult {
    match args.first() {
        Some(Value::Str(k)) => {
            let val = CFG_KEYS.with(|c| c.borrow().get(k).cloned().unwrap_or_default());
            Ok(Value::Str(val))
        }
        _ => Err("H0001: config::get bad args"),
    }
}

fn host_time_now_us(_args: &[Value]) -> HostResult {
    Ok(Value::Int(1000))
}

fn host_log_info(_args: &[Value]) -> HostResult {
    Ok(Value::None)
}

fn build_host_v1() -> HostAdapter {
    let mut host = HostAdapter::new();
    host.register("gfx2d", "open", host_gfx_open);
    host.register("gfx2d", "clear", host_gfx_noop_draw);
    host.register("gfx2d", "rect", host_gfx_noop_draw);
    host.register("gfx2d", "rounded_rect", host_gfx_noop_draw);
    host.register("gfx2d", "glass_panel", host_gfx_noop_draw);
    host.register("gfx2d", "shadow", host_gfx_noop_draw);
    host.register("gfx2d", "text", host_gfx_noop_draw);
    host.register("gfx2d", "present", host_gfx_noop_draw);
    host.register("gfx2d", "close", host_gfx_noop_draw);
    host.register("input", "replay_step", host_input_replay_step);
    host.register("audio", "tone", host_audio_tone);
    host.register("metrics", "frame_begin", host_metrics_begin);
    host.register("metrics", "frame_end", host_metrics_end);
    host.register("fs", "write_text", host_fs_write_text);
    host.register("fs", "read_text", host_fs_read_text);
    host.register("config", "set", host_config_set);
    host.register("config", "get", host_config_get);
    host.register("time", "now_us", host_time_now_us);
    host.register("log", "info", host_log_info);
    host
}

fn compile_v1_bytes(src: &str) -> Vec<u8> {
    let parsed = parse_source(src);
    assert!(
        parsed.diagnostics.is_empty(),
        "parse failed: {:?}",
        parsed.diagnostics
    );
    let emitted = emit_with_abi(&parsed.source, 1);
    assert!(
        emitted.errors.is_empty(),
        "emit failed: {:?}",
        emitted.errors
    );
    assert_eq!(emitted.module.abi_version, 1);
    emitted.module.serialize()
}

#[test]
fn snake_benchmark_is_deterministic_under_host_v1() {
    let bytes = compile_v1_bytes(include_str!("../../../benchmarks/snake.cl"));
    reset_mock_state();
    let vm1 = Vm::from_module_with_host(&bytes, build_host_v1()).expect("load snake");
    let r1 = vm1.run("main").expect("run snake 1");
    let draws1 = DRAW_OPS.with(|d| *d.borrow());

    reset_mock_state();
    let vm2 = Vm::from_module_with_host(&bytes, build_host_v1()).expect("load snake");
    let r2 = vm2.run("main").expect("run snake 2");
    assert_eq!(r1, r2);
    match r1 {
        Value::Int(chk) => {
            assert!(
                chk > 0,
                "snake checksum must be positive non-zero, got {chk}"
            );
            println!("[capylang-bench] snake_checksum={chk} draws={draws1}");
        }
        other => panic!("expected Int checksum, got {other:?}"),
    }
    assert!(draws1 > 400);
}

#[test]
fn asteroids_benchmark_is_deterministic_under_host_v1() {
    let bytes = compile_v1_bytes(include_str!("../../../benchmarks/asteroids.cl"));
    reset_mock_state();
    let vm1 = Vm::from_module_with_host(&bytes, build_host_v1()).expect("load asteroids");
    let r1 = vm1.run("main").expect("run asteroids 1");
    let draws1 = DRAW_OPS.with(|d| *d.borrow());

    reset_mock_state();
    let vm2 = Vm::from_module_with_host(&bytes, build_host_v1()).expect("load asteroids");
    let r2 = vm2.run("main").expect("run asteroids 2");
    assert_eq!(r1, r2);
    match r1 {
        Value::Int(chk) => {
            assert!(
                chk > 0,
                "asteroids checksum must be positive non-zero, got {chk}"
            );
            println!("[capylang-bench] asteroids_checksum={chk} draws={draws1}");
        }
        other => panic!("expected Int checksum, got {other:?}"),
    }
    assert!(draws1 > 600);
}

#[test]
fn ui_glass_demo_exercises_fs_config_audio_and_glass_host_v1() {
    let bytes = compile_v1_bytes(include_str!("../../../benchmarks/ui_glass_demo.cl"));
    reset_mock_state();
    let vm = Vm::from_module_with_host(&bytes, build_host_v1()).expect("load ui_glass_demo");
    let res = vm.run("main").expect("run ui_glass_demo");
    assert_eq!(res, Value::Int(1012));
}

#[test]
fn sandbox_escape_script_is_blocked_with_h0001() {
    let bytes = compile_v1_bytes(include_str!("../../../benchmarks/sandbox_escape.cl"));
    reset_mock_state();
    let vm = Vm::from_module_with_host(&bytes, build_host_v1()).expect("load sandbox_escape");
    match vm.run("main") {
        Err(err) if err.code() == "V0016" && err.to_string().contains("H0001") => {}
        other => panic!("expected V0016 / H0001 host rejection, got {other:?}"),
    }
}

#[test]
fn infinite_loop_script_traps_on_instruction_budget() {
    let bytes = compile_v1_bytes(include_str!("../../../benchmarks/infinite_loop.cl"));
    reset_mock_state();
    let vm = Vm::from_module_with_host(&bytes, build_host_v1()).expect("load infinite_loop");
    match vm.run_with_budget("main", 50_000) {
        Err(err) if err.code() == "V0007" => {}
        other => panic!("expected V0007 budget exceeded, got {other:?}"),
    }
}
