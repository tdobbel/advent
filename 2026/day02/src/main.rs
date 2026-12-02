use anyhow::Result;
use std::collections::HashMap;
use std::{env, fs};

const COLORS: [char; 6] = ['r', 'o', 'y', 'g', 'b', 'v'];

fn main() -> Result<()> {
    let filename = env::args().nth(1).expect("Missing input file");
    let file = fs::read_to_string(filename)?;
    let program = file.trim();

    let color_pos: HashMap<char, usize> =
        HashMap::from_iter(COLORS.iter().enumerate().map(|(i, &c)| (c, i)));

    let mut counter: HashMap<char, usize> = HashMap::new();

    let mut part1 = 0;
    let mut curr = 0;
    for c in program.chars() {
        let next = *color_pos.get(&c).unwrap();
        *counter.entry(c).or_insert(0) += 1;
        part1 += mod_diff(next, curr);
        curr = next;
    }

    println!("Part 1: {}", part1);

    let mut part2 = 0;
    curr = 0;
    for _ in 0..program.len() {
        for i in 0..COLORS.len() {
            let next = (curr + (COLORS.len() - i)) % COLORS.len();
            let color = COLORS[next];
            let n = match counter.get_mut(&color) {
                Some(x) => x,
                None => continue,
            };
            if *n > 0 {
                part2 += mod_diff(next, curr);
                curr = next;
                *n -= 1;
                break;
            }
        }
    }

    println!("Part 2: {}", part2);

    Ok(())
}

fn mod_diff(next: usize, curr: usize) -> usize {
    if next > curr {
        next - curr
    } else {
        COLORS.len() - (curr - next)
    }
}
