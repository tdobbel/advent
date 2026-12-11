#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define ARENA_IMPLEMENTATION
#include "arena.h"
#define STRING_IMPLEMENTATION
#include "string8.h"
#define VECTOR_IMPLEMENTATION
#include "vector.h"

#define MAX_ROBOT 16

typedef struct {
  u32 nx, ny;
  u8 *data;
  u32 *shortest;
} Grid;

u64 solve_region(Grid *grid);
void find_shortest_path(Grid *grid, u32 start);

int main(int argc, char *argv[]) {
  if (argc < 2) {
    fprintf(stderr, "Missing input file\n");
    return EXIT_FAILURE;
  }

  mem_arena *gpa = arena_create(KiB(500));
  string8 file = {0};
  str_read_file(gpa, &file, argv[1]);

  vector *line_vec = VEC_ARENA_CREATE(gpa, string8);
  str_split(line_vec, file, STR8_LIT("\n"));
  string8 *lines = VEC_CAST(line_vec, string8);
  u32 iline = 0, prev = 0;

  u8 *buffer = NULL;
  u32 *shortest = NULL;

  u64 part1 = 1;

  while (iline <= line_vec->size) {
    if (lines[iline].size == 0 || iline == line_vec->size) {
      u32 ny = iline - prev;
      u32 nx = lines[prev].size;
      buffer = (u8 *)arena_realloc(gpa, buffer, nx * ny);
      shortest = (u32 *)arena_realloc(gpa, shortest, sizeof(u32) * ny * nx);
      memset(shortest, 0xff, sizeof(u32) * ny * nx);
      for (u32 y = 0; y < ny; ++y) {
        memcpy(buffer + nx * y, lines[prev + y].str, nx);
      }
      Grid grid =
          (Grid){.nx = nx, .ny = ny, .data = buffer, .shortest = shortest};
      u64 tot = solve_region(&grid);
      printf("total=%lu\n", tot);
      part1 *= tot;
      prev = iline + 1;
    }
    iline += 1;
  }

  printf("Part 1: %lu\n", part1);

  arena_destroy(gpa);

  return EXIT_SUCCESS;
}

void find_shortest_path(Grid *grid, u32 start) {
  u32 n = 0;
  u32 next[4] = {0};
  u32 y = start / grid->nx;
  u32 x = start - y * grid->nx;
  if (y > 0)
    next[n++] = (y - 1) * grid->nx + (x + 0);
  if (x < grid->nx - 1)
    next[n++] = (y + 0) * grid->nx + (x + 1);
  if (y < grid->ny - 1)
    next[n++] = (y + 1) * grid->nx + (x + 0);
  if (x > 0)
    next[n++] = (y + 0) * grid->nx + (x - 1);
  u32 vnext = grid->shortest[start] + 1;
  for (u32 i = 0; i < n; ++i) {
    u32 idx = next[i];
    if (grid->data[idx] == '#')
      continue;
    if (!(vnext < grid->shortest[idx]))
      continue;
    grid->shortest[idx] = vnext;
    find_shortest_path(grid, idx);
  }
}

u64 solve_region(Grid *grid) {
  u32 nr = 0;
  u32 robots[MAX_ROBOT] = {0};
  u32 ns = 0;
  u32 shelters[MAX_ROBOT] = {0};
  for (u32 y = 0; y < grid->ny; ++y) {
    for (u32 x = 0; x < grid->nx; ++x) {
      u32 idx = y * grid->nx + x;
      if (grid->data[idx] == '@')
        robots[nr++] = idx;
      if (grid->data[idx] == 'S')
        shelters[ns++] = idx;
    }
  }
  assert(ns == nr);
  u32 total = 0;

  for (u32 ir = 0; ir < nr; ++ir) {
    grid->shortest[robots[ir]] = 0;
    find_shortest_path(grid, robots[ir]);
    total += grid->shortest[shelters[ir]];
  }

  return total;
}
