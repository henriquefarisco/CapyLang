import gfx2d::open;
import gfx2d::clear;
import gfx2d::rect;
import gfx2d::rounded_rect;
import gfx2d::text;
import gfx2d::present;
import gfx2d::close;
import input::replay_step;
import audio::tone;
import metrics::frame_begin;
import metrics::frame_end;

fn wrap_pos(v: Int, span: Int) -> Int {
    let r = v % span;
    if r < 0 {
        r + span
    } else {
        r
    }
}

fn next_rng(seed: Int) -> Int {
    (seed * 1103515245 + 12345) & 2147483647
}

fn main() -> Int {
    let win = open(480, 360, "CapyLang Asteroids");
    let dx8 = [0, 3, 4, 3, 0, -3, -4, -3];
    let dy8 = [-4, -3, 0, 3, 4, 3, 0, -3];
    let sx = 240;
    let sy = 180;
    let vx = 1;
    let vy = 0;
    let dir = 2;

    let ax = [64, 140, 320, 410, 95, 365];
    let ay = [72, 260, 88, 240, 175, 130];
    let avx = [2, -2, 1, -2, 2, -1];
    let avy = [1, 2, -2, -1, 1, 2];
    let asize = [24, 24, 18, 24, 18, 24];

    let bx = [0, 0, 0, 0];
    let by = [0, 0, 0, 0];
    let bvx = [0, 0, 0, 0];
    let bvy = [0, 0, 0, 0];
    let blife = [0, 0, 0, 0];

    let seed = 4242;
    let hits = 0;
    let chk = 373592855;
    let frame = 0;

    while frame < 90 {
        frame_begin();

        let act = replay_step(frame);
        if act == 1 {
            dir = (dir + 7) % 8;
        } else if act == 4 {
            dir = (dir + 1) % 8;
        } else if act == 3 {
            vx = clamp(vx + dx8[dir] / 2, -6, 6);
            vy = clamp(vy + dy8[dir] / 2, -6, 6);
        } else if act == 2 {
            let slot = 0;
            let fired = false;
            while slot < 4 && !fired {
                if blife[slot] == 0 {
                    bx[slot] = sx;
                    by[slot] = sy;
                    bvx[slot] = dx8[dir] * 2;
                    bvy[slot] = dy8[dir] * 2;
                    blife[slot] = 18;
                    fired = true;
                    tone(780, 14, 30);
                }
                slot += 1;
            }
        }

        sx = wrap_pos(sx + vx, 480);
        sy = wrap_pos(sy + vy, 320);

        let a = 0;
        while a < 6 {
            ax[a] = wrap_pos(ax[a] + avx[a], 480);
            ay[a] = wrap_pos(ay[a] + avy[a], 320);
            a += 1;
        }

        let b = 0;
        while b < 4 {
            if blife[b] > 0 {
                bx[b] = wrap_pos(bx[b] + bvx[b], 480);
                by[b] = wrap_pos(by[b] + bvy[b], 320);
                blife[b] = blife[b] - 1;
                let k = 0;
                while k < 6 {
                    if blife[b] > 0 && abs(bx[b] - ax[k]) < asize[k] && abs(by[b] - ay[k]) < asize[k] {
                        blife[b] = 0;
                        hits += 1;
                        tone(440, 18, 35);
                        seed = next_rng(seed);
                        ax[k] = wrap_pos((seed / 65536) % 480, 480);
                        seed = next_rng(seed);
                        ay[k] = wrap_pos((seed / 65536) % 320, 320);
                        asize[k] = 14 + (hits % 3) * 4;
                    }
                    k += 1;
                }
            }
            b += 1;
        }

        clear(win, 0x071022);
        rect(win, 12, 36, 456, 308, 0x0D1A34);

        let ri = 0;
        while ri < 6 {
            let sz = asize[ri];
            rounded_rect(win, ax[ri] - sz / 2, ay[ri] + 28 - sz / 2, sz, sz, sz / 3, 0x7A93B8);
            ri += 1;
        }

        let bi = 0;
        while bi < 4 {
            if blife[bi] > 0 {
                rect(win, bx[bi] - 2, by[bi] + 26, 4, 4, 0xFFE07D);
            }
            bi += 1;
        }

        rounded_rect(win, sx - 8, sy + 20, 16, 16, 4, 0x4FE2C1);
        text(win, 20, 12, "CapyLang Asteroids", 0xEFFAF8);

        chk = ((chk * 16777619) ^ (sx + sy * 19 + dir * 41 + hits * 113 + ax[0] * 7 + frame * 11)) & 2147483647;
        frame_end(chk);
        present(win);
        frame += 1;
    }

    close(win);
    chk
}
