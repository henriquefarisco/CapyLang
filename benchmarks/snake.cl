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

fn next_rand(seed: Int) -> Int {
    (seed * 1103515245 + 12345) & 2147483647
}

fn spawn_food(seed: Int, sx: Array, sy: Array) -> Int {
    let cur = next_rand(seed);
    let cand_x = (cur / 65536) % 20;
    cur = next_rand(cur);
    let cand_y = (cur / 65536) % 15;
    let tries = 0;
    while tries < 20 {
        let hit = false;
        let i = 0;
        while i < sx.len() {
            if sx[i] == cand_x && sy[i] == cand_y {
                hit = true;
            }
            i += 1;
        }
        if !hit {
            return cur;
        }
        cur = next_rand(cur);
        cand_x = (cur / 65536) % 20;
        cur = next_rand(cur);
        cand_y = (cur / 65536) % 15;
        tries += 1;
    }
    cur
}

fn main() -> Int {
    let win = open(480, 360, "CapyLang Snake");
    let sx = [10, 9, 8, 7];
    let sy = [7, 7, 7, 7];
    let dir = 2;
    let seed = 1337;
    let food_x = 14;
    let food_y = 7;
    let score = 0;
    let chk = 216613626;
    let frame = 0;

    while frame < 90 {
        frame_begin();

        let step = replay_step(frame);
        if step == 1 && dir != 3 {
            dir = 1;
        } else if step == 2 && dir != 4 {
            dir = 2;
        } else if step == 3 && dir != 1 {
            dir = 3;
        } else if step == 4 && dir != 2 {
            dir = 4;
        }

        let hx = sx[0];
        let hy = sy[0];
        if dir == 1 {
            hy = (hy + 14) % 15;
        } else if dir == 2 {
            hx = (hx + 1) % 20;
        } else if dir == 3 {
            hy = (hy + 1) % 15;
        } else {
            hx = (hx + 19) % 20;
        }

        let ate = (hx == food_x && hy == food_y);
        let len = sx.len();
        if ate {
            sx.push(sx[len - 1]);
            sy.push(sy[len - 1]);
            score += 10;
            tone(660, 20, 40);
            seed = next_rand(seed);
            food_x = (seed / 65536) % 20;
            seed = next_rand(seed);
            food_y = (seed / 65536) % 15;
            seed = spawn_food(seed, sx, sy);
        }

        let k = sx.len() - 1;
        while k > 0 {
            sx[k] = sx[k - 1];
            sy[k] = sy[k - 1];
            k -= 1;
        }
        sx[0] = hx;
        sy[0] = hy;

        clear(win, 0x0B1E28);
        rect(win, 20, 44, 440, 296, 0x102C39);
        rounded_rect(win, 24 + food_x * 22, 48 + food_y * 19, 18, 16, 6, 0xE85D4A);

        let j = 0;
        while j < sx.len() {
            let color = 0x2FD1A8;
            if j == 0 {
                color = 0x7BF2D0;
            }
            rounded_rect(win, 24 + sx[j] * 22, 48 + sy[j] * 19, 18, 16, 5, color);
            j += 1;
        }
        text(win, 24, 16, "CapyLang Snake", 0xEFFAF8);

        chk = ((chk * 16777619) ^ (hx + hy * 31 + food_x * 13 + food_y * 17 + score * 97 + frame * 7)) & 2147483647;
        frame_end(chk);
        present(win);
        frame += 1;
    }

    close(win);
    chk
}
