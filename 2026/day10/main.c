#include <assert.h>
#include <stdint.h>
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

typedef uint16_t u16;

#define MAX_ROBOT 16

#define ABS_DIFF(a, b) ((a) > (b) ? (a) - (b) : (b) - (a))

typedef enum { Up, Right, Down, Left } Direction;

typedef struct {
  u16 nx, ny;
  u8 *data;
  u16 *shortest;
} Grid;

typedef struct {
  u8 ndim;
  u16 moves;
  u16 dist;
  u16 pos[MAX_ROBOT];
} Path;

u8 read_robots_shelters(Grid *grid, u16 robots[MAX_ROBOT],
                        u16 shelters[MAX_ROBOT]);
u64 solve_region(Grid *grid);
void bfs(Grid *grid, u16 start);
u8 move_all(u16 new_pos[MAX_ROBOT], const Grid *grid, const Path *curr,
            Direction d);
u16 get_max_dist(const Grid *grid, const Path *path);
u64 solve_region_v2(Grid *grid, PriorityQueue *queue);
b8 pos_eql(const Path *curr, u16 shelters[MAX_ROBOT]);

Order compare_paths(const void *ctx, const void *a, const void *b) {
  Path *pa = (Path *)a;
  Path *pb = (Path *)b;
  u16 score_a = 2 * pa->moves + pa->dist;
  u16 score_b = 2 * pb->moves + pb->dist;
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
  u16 *shortest = NULL;

  u64 part1 = 1;
  u64 part2 = 1;

  PriorityQueue *queue = PRIORITY_QUEUE_CREATE(Path, NULL, compare_paths);

  while (iline <= line_vec->size) {
    if (lines[iline].size == 0 || iline == line_vec->size) {
      u32 ny = iline - prev;
      u32 nx = lines[prev].size;
      buffer = (u8 *)arena_realloc(gpa, buffer, nx * ny);
      shortest = (u16 *)arena_realloc(gpa, shortest, sizeof(u16) * ny * nx);
      for (u32 y = 0; y < ny; ++y) {
        memcpy(buffer + nx * y, lines[prev + y].str, nx);
      }
      // Part 1
      Grid grid =
          (Grid){.nx = nx, .ny = ny, .data = buffer, .shortest = shortest};
      u64 tot = solve_region(&grid);
      part1 *= tot;

      // Part 2
      tot = solve_region_v2(&grid, queue);
      part2 *= tot;
      prev = iline + 1;
    }
    iline += 1;
  }

  priority_queue_deinit(queue);

  printf("Part 1: %lu\n", part1);
  printf("Part 2: %lu\n", part2);

  arena_destroy(gpa);

  return EXIT_SUCCESS;
}

void bfs(Grid *grid, u16 start) {
  grid->shortest[start] = 0;
  Queue *queue = QUEUE_CREATE(u16);
  queue_push(queue, &start);

  u16 curr;
  u16 next[4] = {0};
  while (queue_pop(queue, &curr)) {
    u8 n = 0;
    u16 y = curr / grid->nx;
    u16 x = curr - y * grid->nx;
    if (y > 0)
      next[n++] = (y - 1) * grid->nx + (x + 0);
    if (x < grid->nx - 1)
      next[n++] = (y + 0) * grid->nx + (x + 1);
    if (y < grid->ny - 1)
      next[n++] = (y + 1) * grid->nx + (x + 0);
    if (x > 0)
      next[n++] = (y + 0) * grid->nx + (x - 1);
    u16 vnext = grid->shortest[curr] + 1;
    for (u8 i = 0; i < n; ++i) {
      u16 idx = next[i];
      if (grid->data[idx] == '#')
        continue;
      if (!(vnext < grid->shortest[idx]))
        continue;
      grid->shortest[idx] = vnext;
      queue_push(queue, &idx);
    }
  }

  queue_deinit(queue);
}

u8 read_robots_shelters(Grid *grid, u16 robots[MAX_ROBOT],
                        u16 shelters[MAX_ROBOT]) {
  u8 nr = 0, ns = 0;
  for (u16 y = 0; y < grid->ny; ++y) {
    for (u16 x = 0; x < grid->nx; ++x) {
      u16 idx = y * grid->nx + x;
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
  u16 robots[MAX_ROBOT] = {0};
  u16 shelters[MAX_ROBOT] = {0};
  u8 n_robot = read_robots_shelters(grid, robots, shelters);
  u32 total = 0;

  memset(grid->shortest, 0xff, sizeof(u16) * grid->nx * grid->ny);
  for (u8 ir = 0; ir < n_robot; ++ir) {
    bfs(grid, robots[ir]);
    total += grid->shortest[shelters[ir]];
  }

  return total;
}

u8 move_all(u16 new_pos[MAX_ROBOT], const Grid *grid, const Path *curr,
            Direction d) {
  u8 n_moved = 0;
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
    if (grid->data[next_idx] == '#') {
      new_pos[i] = curr->pos[i];
    } else {
      new_pos[i] = next_idx;
      n_moved++;
    }
  }
  return n_moved;
}

b8 pos_eql(const Path *curr, u16 shelters[MAX_ROBOT]) {
  for (u32 i = 0; i < curr->ndim; ++i) {
    if (curr->pos[i] != shelters[i])
      return false;
  }
  return true;
}

u16 get_max_dist(const Grid *grid, const Path *path) {
  u16 worst = 0;
  for (u8 i = 0; i < path->ndim; ++i) {
    u16 d = grid->shortest[path->pos[i]];
    if (d > worst)
      worst = d;
  }
  return worst;
}

u64 solve_region_v2(Grid *grid, PriorityQueue *queue) {
  u16 robots[MAX_ROBOT] = {0};
  u16 shelters[MAX_ROBOT] = {0};
  u8 ndim = read_robots_shelters(grid, robots, shelters);

  memset(grid->shortest, 0xff, sizeof(u16) * grid->nx * grid->ny);
  for (u8 i = 0; i < ndim; ++i) {
    bfs(grid, shelters[i]);
  }

  hash_map_context ctx = (hash_map_context){
      .key_size = ndim * sizeof(u16), .value_size = sizeof(b8), .alloc = NULL};
  hash_map *visited = hm_init(BASE_HM_CAPACITY, ctx, wyhash_auto, bytes_eql);

  Path start = (Path){.ndim = ndim, .moves = 0};
  memcpy(start.pos, robots, ndim * sizeof(u16));
  start.dist = get_max_dist(grid, &start);

  priority_queue_reset(queue);
  priority_queue_push(queue, &start);

  Path curr;
  b8 solved = false;
  hm_put(visited, start.pos, &solved);
  while (priority_queue_pop(queue, &curr)) {
    if (pos_eql(&curr, shelters)) {
      solved = true;
      break;
    }
    for (u32 d = 0; d < 4; ++d) {
      Path next = (Path){.ndim = ndim, .moves = curr.moves + 1};
      u8 nmov = move_all(next.pos, grid, &curr, d);
      if (nmov == 0)
        continue;
      if (hm_contains_key(visited, next.pos))
        continue;
      next.dist = get_max_dist(grid, &next);
      hm_put(visited, next.pos, &solved);
      priority_queue_push(queue, &next);
    }
  }

  hm_deinit(visited);

  return solved ? curr.moves : 0;
}
