use anyhow::Result;
use std::collections::{HashSet, VecDeque};
use std::io::{BufRead, BufReader};
use std::{env, fs};

enum Condition {
    Greater(i64),
    Lower(i64),
}

enum Operation {
    Add(i64),
    Substract(i64),
}

struct Instruction {
    op: Operation,
    cdt: Option<Condition>,
}

fn main() -> Result<()> {
    let filename = env::args().nth(1).expect("Missing input file");
    let file = fs::File::open(filename)?;
    let reader = BufReader::new(file);

    let mut program: Vec<Instruction> = Vec::new();

    for line in reader.lines() {
        let line = line?;
        let words: Vec<&str> = line.split_whitespace().collect();
        let cdt = if words.len() == 5 {
            None
        } else {
            let rhs: i64 = words[8].parse()?;
            if words[7] == ">" {
                Some(Condition::Greater(rhs))
            } else {
                Some(Condition::Lower(rhs))
            }
        };
        let op = if words[3] == "+" {
            let rhs: i64 = words[4].parse()?;
            Operation::Add(rhs)
        } else {
            let lhs: i64 = words[2].parse()?;
            Operation::Substract(lhs)
        };
        program.push(Instruction { op, cdt });
    }
    let part1 = run_program(&program, 2026);
    // println!("Part 1: {}", part1);

    program.reverse();
    let mut seeds: HashSet<i64> = HashSet::new();
    reverse_program(&program, 2026, &mut seeds);
    // println!("Part 2: {}", seeds.len());

    Ok(())
}

fn run_program(program: &[Instruction], input: i64) -> i64 {
    let mut acc: i64 = input;
    for ins in program.iter() {
        if let Some(cond) = &ins.cdt {
            match cond {
                Condition::Lower(rhs) => {
                    if acc >= *rhs {
                        continue;
                    }
                }
                Condition::Greater(rhs) => {
                    if acc <= *rhs {
                        continue;
                    }
                }
            }
        }
        match ins.op {
            Operation::Add(rhs) => acc += rhs,
            Operation::Substract(lhs) => acc = lhs - acc,
        }
    }
    acc
}

fn reverse_program(program: &[Instruction], input: i64, seeds: &mut HashSet<i64>) {
    let mut queue: VecDeque<(usize, i64)> = VecDeque::new();
    queue.push_back((0, input));
    while let Some((idx, acc)) = queue.pop_front() {
        println!("{} {}", idx, acc);
        if idx == program.len() {
            seeds.insert(acc);
            continue;
        }
        let prev: i64 = match program[idx].op {
            Operation::Add(rhs) => acc - rhs,
            Operation::Substract(lhs) => lhs - acc,
        };
        match &program[idx].cdt {
            None => queue.push_back((idx + 1, prev)),
            Some(c) => match c {
                Condition::Greater(rhs) => match (prev > *rhs, acc <= *rhs) {
                    (true, true) => {
                        queue.push_back((idx + 1, prev));
                        queue.push_back((idx + 1, acc));
                    }
                    (true, false) => queue.push_back((idx + 1, prev)),
                    (false, true) => queue.push_back((idx + 1, acc)),
                    (false, false) => {}
                },
                Condition::Lower(rhs) => match (prev < *rhs, acc >= *rhs) {
                    (true, true) => {
                        queue.push_back((idx + 1, prev));
                        queue.push_back((idx + 1, acc));
                    }
                    (true, false) => queue.push_back((idx + 1, prev)),
                    (false, true) => queue.push_back((idx + 1, acc)),
                    (false, false) => {}
                },
            },
        }
    }
}
