use anyhow::Result;
use std::collections::HashSet;
use std::{env, fs};

#[derive(Debug)]
enum Button {
    Octal,
    Bksp,
    Number(u32),
    Multiply(u32),
    Divide(u32),
    Replace(char, char),
}

fn main() -> Result<()> {
    let filename = env::args().nth(1).expect("Missing input file");
    let content = fs::read_to_string(filename)?;
    let content = content.trim();
    let buttons: Vec<Button> = content
        .split_whitespace()
        .map(|s| Button::parse(s).unwrap())
        .collect();
    let mut values: HashSet<u32> = HashSet::new();
    get_all_values(&mut values, &buttons, 0, 0);

    let part1: u32 = values.iter().sum();
    println!("Part 1: {}", part1);

    values.clear();
    solve_part2(&mut values, &buttons, 0);
    let part2: u32 = values.iter().sum();
    println!("Part 2: {}", part2);

    Ok(())
}

fn get_all_values(values: &mut HashSet<u32>, buttons: &[Button], curr: u32, n_pressed: u32) {
    values.insert(curr);
    if n_pressed == 3 {
        return;
    }
    for button in buttons.iter() {
        let next = button.apply(curr);
        get_all_values(values, buttons, next, n_pressed + 1);
    }
}

fn solve_part2(values: &mut HashSet<u32>, buttons: &[Button], curr: u32) {
    values.insert(curr);
    for button in buttons.iter() {
        let next = button.apply(curr);
        if next > 9999 {
            continue;
        }
        if values.contains(&next) {
            continue;
        }
        solve_part2(values, buttons, next);
    }
}

impl Button {
    fn parse(s: &str) -> Result<Self> {
        let inner = &s[1..s.len() - 1];
        if inner == "oct" {
            return Ok(Self::Octal);
        }
        if inner == "bksp" {
            return Ok(Self::Bksp);
        }
        if inner.len() == 1 {
            let num: u32 = inner.parse()?;
            return Ok(Self::Number(num));
        }
        if &inner[0..1] == "*" {
            let num: u32 = inner[1..].parse()?;
            return Ok(Self::Multiply(num));
        }
        if &inner[0..1] == "/" {
            let num: u32 = inner[1..].parse()?;
            return Ok(Self::Divide(num));
        }
        let a = inner.chars().next().unwrap();
        let b = inner.chars().last().unwrap();

        Ok(Self::Replace(a, b))
    }

    fn apply(self: &Self, num: u32) -> u32 {
        match self {
            Self::Number(x) => num * 10 + x,
            Self::Bksp => num / 10,
            Self::Multiply(x) => num * x,
            Self::Divide(x) => num / x,
            Self::Replace(a, b) => {
                let num_str = format!("{}", num);
                num_str
                    .replace(&a.to_string(), &b.to_string())
                    .parse()
                    .unwrap()
            }
            Self::Octal => {
                let oct = format!("{:o}", num);
                oct.parse().unwrap()
            }
        }
    }
}
