# Advent of Code 2025 - Zig
This repository serves as a crash course in Zig by working on practical puzzles. I try to explore
as much of the Zig language as possible, but one can only get so creative with the relatively
limited problem domains of AoC problems.

## Building
To compile the different days, only the Zig compiler is required. Each day is defined as a custom
build step, making it easier to run the code. For example, Day 4 is executed as follows:
```sh
zig build day4
```
which will compile and run `day4/main.zig` in the `day4` folder.

