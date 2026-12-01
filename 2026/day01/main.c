#include <stdio.h>
#include <stdlib.h>

#define ARENA_IMPLEMENTATION
#include "arena.h"
#define STRING_IMPLEMENTATION
#include "string8.h"
#define VECTOR_IMPLEMENTATION
#include "vector.h"
#define HASHMAP_IMPLEMENTATION
#include "hash_map.h"

int sort_most_common(const void *a, const void *b);

int main(int argc, char *argv[]) {
  if (argc < 2) {
    fprintf(stderr, "Missing input file\n");
    return EXIT_FAILURE;
  }

  mem_arena *gpa = arena_create(KiB(100));

  string8 file = {0};
  str_read_file(gpa, &file, argv[1]);

  vector *line_vec = VEC_CREATE(string8);
  str_split(line_vec, str_trim(file), STR8_LIT("\n"));
  string8 *lines = VEC_CAST(line_vec, string8);

  hash_map *counter = AUTO_HASHMAP(u32, u32);

  for (u32 i = 0; i < line_vec->size; ++i) {
    u32 num = str_parse_unsigned(lines[i]);
    kv_entry entry = hm_get_or_put(counter, &num);
    u32 *n = (u32 *)entry.value_ptr;
    if (!entry.found_existing)
      *n = 0;
    *n += 1;
  }
  vector_deinit(line_vec);

  u32 n = counter->size;
  u32 *data = ALLOC_ARRAY(gpa, u32, 2 * n);
  kv_iterator iter = hm_iterator(counter);
  u32 i = 0;
  while (get_next(&iter)) {
    data[2 * i + 0] = *(u32 *)iter.key_ptr;
    data[2 * i + 1] = *(u32 *)iter.value_ptr;
    i++;
  }

  qsort(data, n, 2 * sizeof(u32), sort_most_common);
  u32 part1 = data[0] * data[2] * data[4];
  printf("Part 1: %u\n", part1);
  u32 part2 = data[2 * (n - 1)] * data[2 * (n - 2)] * data[2 * (n - 3)];
  printf("Part 2: %u\n", part2);

  hm_deinit(counter);
  arena_destroy(gpa);

  return EXIT_SUCCESS;
}

int sort_most_common(const void *a, const void *b) {
  u32 cntrA = *((u32 *)a + 1);
  u32 cntrB = *((u32 *)b + 1);
  return cntrB - cntrA;
}
