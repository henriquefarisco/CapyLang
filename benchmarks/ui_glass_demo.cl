import gfx2d::open;
import gfx2d::clear;
import gfx2d::glass_panel;
import gfx2d::rounded_rect;
import gfx2d::shadow;
import gfx2d::text;
import gfx2d::present;
import gfx2d::close;
import fs::write_text;
import fs::read_text;
import config::set;
import config::get;
import audio::tone;
import time::now_us;
import log::info;

fn main() -> Int {
    let ok = write_text("demo.txt", "capyos-v1");
    if !ok {
        return -1;
    }
    let body = read_text("demo.txt");
    if body != "capyos-v1" {
        return -2;
    }
    set("mode", "glass");
    let cfg = get("mode");
    if cfg != "glass" {
        return -3;
    }
    let t0 = now_us();
    info("ui_glass_demo ok");
    tone(528, 25, 35);

    let win = open(480, 320, "CapyLang Glass UI");
    let f = 0;
    while f < 12 {
        clear(win, 0x0A3D45);
        shadow(win, 44, 48, 392, 224, 18, 12, 48);
        glass_panel(win, 44, 44, 392, 224, 18, 0xF6FAF8, 210);
        rounded_rect(win, 68, 188, 140 + f * 4, 24, 10, 0x006B60);
        text(win, 68, 72, "CapyLang Native Glass UI", 0x102F31);
        text(win, 68, 108, "Aguas do Brasil - CapyDisplay 2.0", 0x456461);
        present(win);
        f += 1;
    }
    close(win);
    if t0 >= 0 {
        1000 + f
    } else {
        -4
    }
}
