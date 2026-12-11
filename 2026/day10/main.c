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
#define HASHMAP_IMPLEMENTATION
#include "hash_map.h"

#define MAX_ROBOT 16

#define ABS_DIFF(a, b) ((a) > (b) ? (a) - (b) : (b) - (a))

typedef enum { Up, Right, Down, Left } Direction;

typedef struct {
  u32 nx, ny;
  u8 *data;
  u32 *shortest;
} Grid;

typedef struct {
  u32 ndim;
  u32 moves;
  u32 dist;
  u32 pos[MAX_ROBOT];
} Path;

u32 read_robots_shelters(Grid *grid, u32 robots[MAX_ROBOT],
                         u32 shelters[MAX_ROBOT]);
u64 solve_region(Grid *grid);
void find_shortest_path(Grid *grid, u32 start);
u32 compute_summed_distance(const Grid *grid, u32 ndim, u32 robots[MAX_ROBOT],
                            u32 shelters[MAX_ROBOT]);
void move_all(u32 new_pos[MAX_ROBOT], const Grid *grid, const Path *curr,
              Direction d);
u64 solve_region_v2(Grid *grid, hash_map *visited, PriorityQueue *queue);
b8 pos_eql(const Path *curr, u32 shelters[MAX_ROBOT]);

Order compare_paths(const void *ctx, const void *a, const void *b) {
  Path *pa = (Path *)a;
  Path *pb = (Path *)b;
  u32 score_a = pa->ndim * pa->moves + pa->dist;
  u32 score_b = pb->ndim * pb->moves + pb->dist;
  return score_a < score_b ? lt : score_a > score_b ? gt : eq;
}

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

  PriorityQueue *queue = PRIORITY_QUEUE_CREATE(Path, NULL, compare_paths);
  hash_map *visited = AUTO_HASHMAP(u32[MAX_ROBOT], b8);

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
      // Part 1
      Grid grid =
          (Grid){.nx = nx, .ny = ny, .data = buffer, .shortest = shortest};
      u64 tot = solve_region(&grid);
      part1 *= tot;

      // Part 2
      tot = solve_region_v2(&grid, visited, queue);
      printf("Part2, tot=%lu\n", tot);
      prev = iline + 1;
    }
    iline += 1;
  }

  priority_queue_deinit(queue);
  hm_deinit(visited);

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

u32 read_robots_shelters(Grid *grid, u32 robots[MAX_ROBOT],
                         u32 shelters[MAX_ROBOT]) {

  u32 nr = 0, ns = 0;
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
  return nr;
}

u64 solve_region(Grid *grid) {
  u32 robots[MAX_ROBOT] = {0};
  u32 shelters[MAX_ROBOT] = {0};
  u32 n_robot = read_robots_shelters(grid, robots, shelters);
  u32 total = 0;

  for (u32 ir = 0; ir < n_robot; ++ir) {
    grid->shortest[robots[ir]] = 0;
    find_shortest_path(grid, robots[ir]);
    total += grid->shortest[shelters[ir]];
  }

  return total;
}

u32 compute_summed_distance(const Grid *grid, u32 ndim, u32 robots[MAX_ROBOT],
                            u32 shelters[MAX_ROBOT]) {
  u32 total = 0;
  for (u32 i = 0; i < ndim; ++i) {
    u32 xr = robots[i] % grid->nx;
    u32 yr = robots[i] / grid->nx;
    u32 xs = shelters[i] % grid->nx;
    u32 ys = shelters[i] / grid->nx;
    total += ABS_DIFF(xr, xs) + ABS_DIFF(yr, ys);
  }
  return total;
}

void move_all(u32 new_pos[MAX_ROBOT], const Grid *grid, const Path *curr,
              Direction d) {
  for (u32 i = 0; i < curr->ndim; ++i) {
    u32 x = curr->pos[i] % grid->nx;
    u32 y = curr->pos[i] / grid->nx;
    switch (d) {
    case Up: {
      y -= 1;
    } break;
    case Right: {
      x += 1;
    } break;
    case Down: {
      y += 1;
    } break;
    case Left: {
      x -= 1;
    } break;
    }
    u32 next_idx = y * grid->nx + x;
    new_pos[i] = grid->data[next_idx] == '#' ? curr->pos[i] : next_idx;
  }
}

b8 pos_eql(const Path *curr, u32 shelters[MAX_ROBOT]) {
  for (u32 i = 0; i < curr->ndim; ++i) {
    if (curr->pos[i] != shelters[i])
      return false;
  }
  return true;
}

u64 solve_region_v2(Grid *grid, hash_map *visited, PriorityQueue *queue) {
  u32 robots[MAX_ROBOT] = {0};
  u32 shelters[MAX_ROBOT] = {0};
  u32 n_robot = read_robots_shelters(grid, robots, shelters);

  hm_reset(visited);

  Path start = (Path){.ndim = n_robot, .moves = 0};
  memcpy(start.pos, robots, n_robot * sizeof(u32));
  start.dist = compute_summed_distance(grid, n_robot, robots, shelters);

  priority_queue_reset(queue);
  priority_queue_push(queue, &start);

  Path curr;
  u32 next_pos[MAX_ROBOT] = {0};
  b8 solved = false;
  while (priority_queue_pop(queue, &curr)) {
    if (pos_eql(&curr, shelters)) {
      solved = true;
      break;
    }
    for (u32 d = 0; d < 4; ++d) {
      move_all(next_pos, grid, &curr, d);
      if (hm_contains_key(visited, next_pos))
        continue;
      u32 dist = compute_summed_distance(grid, curr.ndim, next_pos, shelters);
      Path next =
          (Path){.ndim = curr.ndim, .moves = curr.moves + 1, .dist = dist};
      memcpy(next.pos, next_pos, n_robot * sizeof(u32));
      hm_put(visited, next_pos, &solved);
      priority_queue_push(queue, &next);
    }
  }
  return solved ? curr.moves : 0;
}
