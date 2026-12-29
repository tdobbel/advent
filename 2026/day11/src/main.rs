use anyhow::Result;
use std::io::{BufRead, BufReader};
use std::{env, fs};

#[derive(Copy, Clone)]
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
    println!("Part 1: {}", part1);

    program.reverse();
    let part2 = reverse_program(&program, 2026);
    println!("Part 2: {}", part2);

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

fn reverse_program(program: &[Instruction], input: i64) -> i64 {
    let mut intervals: Vec<(i64, i64)> = Vec::new();
    intervals.push((input, input));
    for p in program.iter() {
        let mut next_gen: Vec<(i64, i64)> = Vec::new();
        while let Some(curr) = intervals.pop() {
            let prev = match p.op {
                Operation::Add(rhs) => (curr.0 - rhs, curr.1 - rhs),
                Operation::Substract(lhs) => (lhs - curr.1, lhs - curr.0),
            };
            match p.cdt {
                None => next_gen.push(prev),
                Some(c) => match c {
                    Condition::Greater(rhs) => {
                        if prev.1 > rhs {
                            next_gen.push((prev.0.max(rhs + 1), prev.1))
                        }
                        if curr.0 <= rhs {
                            next_gen.push((curr.0, curr.1.min(rhs)))
                        }
                    }
                    Condition::Lower(rhs) => {
                        if prev.0 < rhs {
                            next_gen.push((prev.0, prev.1.min(rhs - 1)));
                        }
                        if curr.1 >= rhs {
                            next_gen.push((curr.0.max(rhs), curr.1));
                        }
                    }
                },
            }
        }
        next_gen.sort_by_key(|a| a.0);
        intervals = Vec::new();
        let mut i0 = next_gen[0];
        for i1 in next_gen.iter().skip(1) {
            if i1.0 <= i0.1 + 1 {
                i0 = (i0.0, i0.1.max(i1.1));
            } else {
                intervals.push(i0);
                i0 = *i1;
            }
        }
        intervals.push(i0);
    }
    intervals.iter().map(|i| i.1 - i.0 + 1).sum()
}
