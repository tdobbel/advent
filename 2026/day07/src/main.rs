use anyhow::{Result, anyhow};
use std::collections::HashMap;
use std::{env, fs};

#[derive(Clone)]
enum Information {
    Absolute(i32, i32),
    Relative(String, i32, i32),
    Between(String, String),
}

#[derive(Clone)]
struct Position {
    value: Option<(i32, i32)>,
    info: Information,
}

fn main() -> Result<()> {
    let filename = env::args().nth(1).expect("Missing input file\n");
    let file = fs::read_to_string(filename)?;
    let mut positions: HashMap<&str, Position> = HashMap::new();
    for line in file.trim().split("\n") {
        let words: Vec<&str> = line.split_whitespace().collect();
        let name = words[0];
        match words[2].chars().next().unwrap() {
            'a' => {
                let (x_str, y_str) = words[3].split_once(",").unwrap();
                let x: i32 = x_str.parse()?;
                let y: i32 = y_str.parse()?;
                let pos = Position {
                    value: Some((x, y)),
                    info: Information::Absolute(x, y),
                };
                positions.insert(name, pos);
            }
            'b' => {
                let pos = Position {
                    value: None,
                    info: Information::Between(words[3].to_string(), words[5].to_string()),
                };
                positions.insert(name, pos);
            }
            '+' | '-' => {
                let (x_str, y_str) = words[2].split_once(",").unwrap();
                let dx: i32 = x_str.parse()?;
                let dy: i32 = y_str.parse()?;
                let pos = Position {
                    value: None,
                    info: Information::Relative(words[4].to_string(), dx, dy),
                };
                positions.insert(name, pos);
            }
            _ => return Err(anyhow!("Invalid line")),
        }
    }

    let keys: Vec<&str> = positions.keys().copied().collect();
    loop {
        for key in keys.iter() {
            let v = positions.get(key).unwrap();
            if v.value.is_some() {
                continue;
            }
            let pos = match &v.info {
                Information::Absolute(x, y) => Some((*x, *y)),
                Information::Between(a_str, b_str) => {
                    let (pos_a, pos_b) =
                        match (positions.get(a_str.as_str()), positions.get(b_str.as_str())) {
                            (Some(a), Some(b)) => (a, b),
                            _ => continue,
                        };
                    if let (Some((xa, ya)), Some((xb, yb))) = (pos_a.value, pos_b.value) {
                        Some(((xa + xb) / 2, (ya + yb) / 2))
                    } else {
                        None
                    }
                }
                Information::Relative(other_str, dx, dy) => {
                    let pos = match positions.get(other_str.as_str()) {
                        Some(p) => p,
                        None => continue,
                    };
                    if let Some((x, y)) = pos.value {
                        Some((x + dx, y + dy))
                    } else {
                        None
                    }
                }
            };
            positions.insert(
                key,
                Position {
                    value: pos,
                    info: v.info.clone(),
                },
            );
        }
        if positions.get("SHOVEL").unwrap().value.is_some() {
            break;
        }
    }

    let shovel_pos = positions.get("SHOVEL").unwrap().value.unwrap();
    println!("Part 1: {},{}", shovel_pos.0, shovel_pos.1);

    Ok(())
}
