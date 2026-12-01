use anyhow::Result;
use std::collections::HashMap;
use std::env;
use std::fs;

fn main() -> Result<()> {
    let filename = env::args().nth(1).expect("Missing input file");
    let content = fs::read_to_string(filename)?;
    let numbers: Vec<u32> = content
        .trim_end()
        .split("\n")
        .map(|x| x.parse().unwrap())
        .collect();
    let mut counter: HashMap<u32, usize> = HashMap::new();
    for num in numbers.iter() {
        let n = counter.entry(*num).or_insert(0);
        *n += 1;
    }
    let mut num_count: Vec<(u32, usize)> = counter.iter().map(|(&n, &c)| (n, c)).collect();
    num_count.sort_by(|a, b| b.1.cmp(&a.1));
    let part1 = num_count[0].0 * num_count[1].0 * num_count[2].0;
    println!("Part 1: {part1}");
    num_count.reverse();
    let part2 = num_count[0].0 * num_count[1].0 * num_count[2].0;
    println!("Part 2: {part2}");
    Ok(())
}
