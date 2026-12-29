use anyhow::{Result, anyhow};
use std::collections::HashMap;
use std::mem::swap;
use std::{env, fs};

type Location<'a> = HashMap<&'a str, Option<(i32, i32)>>;

struct Between<'a> {
    mid: &'a str,
    a: &'a str,
    b: &'a str,
}

struct Relative<'a> {
    a: &'a str,
    b: &'a str,
    b2a: (i32, i32),
}

struct Puzzle<'a> {
    positions: Location<'a>,
    betweens: Vec<Between<'a>>,
    relatives: Vec<Relative<'a>>,
}

fn main() -> Result<()> {
    let filename = env::args().nth(1).expect("Missing input file\n");
    let file = fs::read_to_string(filename)?;
    let mut positions: Location = HashMap::new();
    let mut betw = Vec::new();
    let mut rels = Vec::new();
    for line in file.trim().split("\n") {
        let words: Vec<&str> = line.split_whitespace().collect();
        let name = words[0];
        positions.entry(name).or_insert(None);
        match words[2].chars().next().unwrap() {
            'a' => {
                let (x_str, y_str) = words[3].split_once(",").unwrap();
                let x: i32 = x_str.parse()?;
                let y: i32 = y_str.parse()?;
                positions.insert(name, Some((x, y)));
            }
            'b' => {
                let a = words[3];
                let b = words[5];
                positions.entry(a).or_insert(None);
                positions.entry(b).or_insert(None);
                betw.push(Between { mid: name, a, b });
            }
            '+' | '-' => {
                let (x_str, y_str) = words[2].split_once(",").unwrap();
                let dx: i32 = x_str.parse()?;
                let dy: i32 = y_str.parse()?;
                let b = words[4];
                positions.entry(b).or_insert(None);
                rels.push(Relative {
                    a: name,
                    b,
                    b2a: (dx, dy),
                });
            }
            _ => return Err(anyhow!("Invalid line")),
        }
    }

    let mut puzzle = Puzzle {
        positions,
        betweens: betw,
        relatives: rels,
    };

    while remove_duplicates(&mut puzzle) {}
    puzzle.solve();

    match puzzle.positions.get("SHOVEL").unwrap() {
        Some(p) => println!("SHOVEL is at {},{}", p.0, p.1),
        None => return Err(anyhow!("Could not find the shovel!")),
    }

    match puzzle.positions.get("X").unwrap() {
        Some(p) => println!("X is at {},{}", p.0, p.1),
        None => return Err(anyhow!("Could not find X!")),
    }

    Ok(())
}

impl<'a> Puzzle<'a> {
    fn rename(&mut self, old: &'a str, new: &'a str) {
        if old == new {
            // nothing to do
            return;
        }
        let mut old_name = old;
        let mut new_name = new;
        if old == "X" || old == "SHOVEL" {
            swap(&mut old_name, &mut new_name);
        }
        // println!("Rename {} to {}", old_name, new_name);
        for rel in self.relatives.iter_mut() {
            if rel.a == old_name {
                rel.a = new_name;
            }
            if rel.b == old_name {
                rel.b = new_name;
            }
        }

        for betw in self.betweens.iter_mut() {
            if betw.mid == old_name {
                betw.mid = new_name;
            }
            if betw.a == old_name {
                betw.a = new_name;
            }
            if betw.b == old_name {
                betw.b = new_name;
            }
        }

        if let Some(p) = self.positions.get(old_name).unwrap() {
            self.positions.insert(new_name, Some(*p));
        }
    }

    fn solve(&mut self) {
        loop {
            let mut did_someting = false;
            for betw in self.betweens.iter() {
                let pos_a = self.positions.get(betw.a).unwrap();
                let pos_b = self.positions.get(betw.b).unwrap();
                let pos_c = self.positions.get(betw.mid).unwrap();
                match (pos_a, pos_b, pos_c) {
                    (None, Some(pb), Some(pc)) => {
                        let xa = 2 * pc.0 - pb.0;
                        let ya = 2 * pc.1 - pb.1;
                        self.positions.insert(betw.a, Some((xa, ya)));
                    }
                    (Some(pa), None, Some(pc)) => {
                        let xb = 2 * pc.0 - pa.0;
                        let yb = 2 * pc.1 - pa.1;
                        self.positions.insert(betw.b, Some((xb, yb)));
                    }
                    (Some(pa), Some(pb), None) => {
                        let xc = (pa.0 + pb.0) / 2;
                        let yc = (pa.1 + pb.1) / 2;
                        self.positions.insert(betw.mid, Some((xc, yc)));
                    }
                    _ => continue,
                }
                did_someting = true;
            }

            for rel in self.relatives.iter() {
                let pos_a = self.positions.get(rel.a).unwrap();
                let pos_b = self.positions.get(rel.b).unwrap();
                match (pos_a, pos_b) {
                    (Some(pa), None) => {
                        let xb = pa.0 - rel.b2a.0;
                        let yb = pa.1 - rel.b2a.1;
                        self.positions.insert(rel.b, Some((xb, yb)));
                    }
                    (None, Some(pb)) => {
                        let xa = pb.0 + rel.b2a.0;
                        let ya = pb.1 + rel.b2a.1;
                        self.positions.insert(rel.a, Some((xa, ya)));
                    }
                    _ => continue,
                }
                did_someting = true;
            }
            if !did_someting {
                return;
            }
        }
    }
}

fn remove_duplicates(puzzle: &mut Puzzle) -> bool {
    let mut did_something = false;
    let mut pairs: Vec<(&str, &str)> = Vec::new();
    for i in 0..puzzle.relatives.len() - 1 {
        let a1 = puzzle.relatives[i].a;
        let b1 = puzzle.relatives[i].b;
        let (dx1, dy1) = puzzle.relatives[i].b2a;
        for j in i + 1..puzzle.relatives.len() {
            let mut a2 = puzzle.relatives[j].a;
            let mut b2 = puzzle.relatives[j].b;
            let (mut dx2, mut dy2) = puzzle.relatives[j].b2a;
            if dx1 == -dx2 && dy1 == -dy2 {
                swap(&mut a2, &mut b2);
                dx2 = -dx2;
                dy2 = -dy2;
            }
            if dx1 == dx2 && dy1 == dy2 {
                pairs.push((a1, a2));
                pairs.push((b1, b2));
                puzzle.relatives.remove(j);
                break;
            }
        }
        if !pairs.is_empty() {
            did_something = true;
            break;
        }
    }
    for p in pairs.iter() {
        puzzle.rename(p.0, p.1);
    }

    pairs = vec![];

    for i in 0..puzzle.betweens.len() - 1 {
        let c1 = puzzle.betweens[i].mid;
        let a1 = puzzle.betweens[i].a;
        let b1 = puzzle.betweens[i].b;
        if a1 == b1 {
            pairs.push((a1, c1));
            puzzle.betweens.remove(i);
            break;
        }
        for j in i + 1..puzzle.betweens.len() {
            let c2 = puzzle.betweens[j].mid;
            let a2 = puzzle.betweens[j].a;
            let b2 = puzzle.betweens[j].b;
            if a2 == b2 {
                pairs.push((a2, c2));
                puzzle.betweens.remove(j);
                break;
            }
            if c1 == c2 {
                // Same center point and one matching extremity
                if a1 == a2 {
                    pairs.push((b1, b2));
                } else if a1 == b2 {
                    pairs.push((b1, a2));
                } else if b1 == a2 {
                    pairs.push((a1, b2));
                } else if b1 == b2 {
                    pairs.push((a1, a2));
                }
            } else if (a1 == a2 && b1 == b2) || (a1 == b2 && b1 == a2) {
                // Same extremities
                pairs.push((c1, c2));
            }
            if !pairs.is_empty() {
                puzzle.betweens.remove(j);
                break;
            }
        }

        if !pairs.is_empty() {
            break;
        }
    }

    for p in pairs.iter() {
        did_something = true;
        puzzle.rename(p.0, p.1);
    }

    did_something
}
