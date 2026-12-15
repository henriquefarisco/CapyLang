import fs::read_text;
import log::info;

fn main() -> Int {
    info("attempting disallowed parent traversal");
    let secret = read_text("../etc/users.db");
    if secret == "" {
        0
    } else {
        1
    }
}
