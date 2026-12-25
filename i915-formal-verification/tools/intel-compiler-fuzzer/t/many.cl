kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k0(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 988385u + y) ^ (y >> 25); y = rotate(y + x, 22u); if (x > y) z += x / 7u;
  x = (x * 555767u + y) ^ (y >> 23); y = rotate(y + x, 19u); if (x > y) z += x / 45u;
  x = (x * 343617u + y) ^ (y >> 4); y = rotate(y + x, 4u); if (x > y) z += x / 78u;
  x = (x * 801785u + y) ^ (y >> 21); y = rotate(y + x, 12u); if (x > y) z += x / 53u;
  x = (x * 24517u + y) ^ (y >> 14); y = rotate(y + x, 2u); if (x > y) z += x / 64u;
  x = (x * 830467u + y) ^ (y >> 16); y = rotate(y + x, 12u); if (x > y) z += x / 97u;
  x = (x * 502683u + y) ^ (y >> 18); y = rotate(y + x, 26u); if (x > y) z += x / 50u;
  x = (x * 588579u + y) ^ (y >> 23); y = rotate(y + x, 17u); if (x > y) z += x / 72u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k1(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 475217u + y) ^ (y >> 9); y = rotate(y + x, 16u); if (x > y) z += x / 61u;
  x = (x * 480551u + y) ^ (y >> 24); y = rotate(y + x, 27u); if (x > y) z += x / 97u;
  x = (x * 689005u + y) ^ (y >> 16); y = rotate(y + x, 19u); if (x > y) z += x / 53u;
  x = (x * 468009u + y) ^ (y >> 5); y = rotate(y + x, 22u); if (x > y) z += x / 30u;
  x = (x * 305519u + y) ^ (y >> 12); y = rotate(y + x, 17u); if (x > y) z += x / 72u;
  x = (x * 980389u + y) ^ (y >> 17); y = rotate(y + x, 2u); if (x > y) z += x / 73u;
  x = (x * 449013u + y) ^ (y >> 28); y = rotate(y + x, 24u); if (x > y) z += x / 75u;
  x = (x * 663951u + y) ^ (y >> 4); y = rotate(y + x, 23u); if (x > y) z += x / 63u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k2(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 262873u + y) ^ (y >> 1); y = rotate(y + x, 21u); if (x > y) z += x / 47u;
  x = (x * 182353u + y) ^ (y >> 4); y = rotate(y + x, 10u); if (x > y) z += x / 81u;
  x = (x * 868933u + y) ^ (y >> 3); y = rotate(y + x, 10u); if (x > y) z += x / 31u;
  x = (x * 154785u + y) ^ (y >> 15); y = rotate(y + x, 17u); if (x > y) z += x / 56u;
  x = (x * 988953u + y) ^ (y >> 13); y = rotate(y + x, 10u); if (x > y) z += x / 55u;
  x = (x * 792895u + y) ^ (y >> 5); y = rotate(y + x, 6u); if (x > y) z += x / 40u;
  x = (x * 292419u + y) ^ (y >> 18); y = rotate(y + x, 26u); if (x > y) z += x / 78u;
  x = (x * 95619u + y) ^ (y >> 12); y = rotate(y + x, 12u); if (x > y) z += x / 19u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k3(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 903767u + y) ^ (y >> 17); y = rotate(y + x, 4u); if (x > y) z += x / 29u;
  x = (x * 901149u + y) ^ (y >> 19); y = rotate(y + x, 19u); if (x > y) z += x / 88u;
  x = (x * 974753u + y) ^ (y >> 14); y = rotate(y + x, 11u); if (x > y) z += x / 4u;
  x = (x * 463819u + y) ^ (y >> 24); y = rotate(y + x, 3u); if (x > y) z += x / 26u;
  x = (x * 1036983u + y) ^ (y >> 2); y = rotate(y + x, 30u); if (x > y) z += x / 11u;
  x = (x * 96553u + y) ^ (y >> 18); y = rotate(y + x, 24u); if (x > y) z += x / 78u;
  x = (x * 832355u + y) ^ (y >> 4); y = rotate(y + x, 4u); if (x > y) z += x / 43u;
  x = (x * 358519u + y) ^ (y >> 28); y = rotate(y + x, 18u); if (x > y) z += x / 76u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k4(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 409541u + y) ^ (y >> 18); y = rotate(y + x, 0u); if (x > y) z += x / 76u;
  x = (x * 629269u + y) ^ (y >> 28); y = rotate(y + x, 21u); if (x > y) z += x / 78u;
  x = (x * 733273u + y) ^ (y >> 18); y = rotate(y + x, 7u); if (x > y) z += x / 21u;
  x = (x * 401377u + y) ^ (y >> 18); y = rotate(y + x, 6u); if (x > y) z += x / 66u;
  x = (x * 527845u + y) ^ (y >> 15); y = rotate(y + x, 7u); if (x > y) z += x / 50u;
  x = (x * 466485u + y) ^ (y >> 4); y = rotate(y + x, 13u); if (x > y) z += x / 58u;
  x = (x * 230877u + y) ^ (y >> 10); y = rotate(y + x, 23u); if (x > y) z += x / 53u;
  x = (x * 275471u + y) ^ (y >> 29); y = rotate(y + x, 30u); if (x > y) z += x / 10u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k5(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 706195u + y) ^ (y >> 14); y = rotate(y + x, 15u); if (x > y) z += x / 23u;
  x = (x * 801315u + y) ^ (y >> 5); y = rotate(y + x, 4u); if (x > y) z += x / 24u;
  x = (x * 396745u + y) ^ (y >> 11); y = rotate(y + x, 28u); if (x > y) z += x / 81u;
  x = (x * 38763u + y) ^ (y >> 19); y = rotate(y + x, 4u); if (x > y) z += x / 88u;
  x = (x * 451429u + y) ^ (y >> 20); y = rotate(y + x, 15u); if (x > y) z += x / 57u;
  x = (x * 380707u + y) ^ (y >> 10); y = rotate(y + x, 11u); if (x > y) z += x / 22u;
  x = (x * 589115u + y) ^ (y >> 23); y = rotate(y + x, 8u); if (x > y) z += x / 90u;
  x = (x * 896499u + y) ^ (y >> 0); y = rotate(y + x, 15u); if (x > y) z += x / 45u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k6(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 989909u + y) ^ (y >> 30); y = rotate(y + x, 18u); if (x > y) z += x / 85u;
  x = (x * 812343u + y) ^ (y >> 0); y = rotate(y + x, 30u); if (x > y) z += x / 21u;
  x = (x * 837817u + y) ^ (y >> 20); y = rotate(y + x, 20u); if (x > y) z += x / 80u;
  x = (x * 549821u + y) ^ (y >> 8); y = rotate(y + x, 30u); if (x > y) z += x / 15u;
  x = (x * 118167u + y) ^ (y >> 8); y = rotate(y + x, 12u); if (x > y) z += x / 7u;
  x = (x * 57747u + y) ^ (y >> 20); y = rotate(y + x, 2u); if (x > y) z += x / 10u;
  x = (x * 226111u + y) ^ (y >> 4); y = rotate(y + x, 5u); if (x > y) z += x / 19u;
  x = (x * 805679u + y) ^ (y >> 8); y = rotate(y + x, 14u); if (x > y) z += x / 93u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k7(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 401027u + y) ^ (y >> 20); y = rotate(y + x, 21u); if (x > y) z += x / 50u;
  x = (x * 1035185u + y) ^ (y >> 5); y = rotate(y + x, 20u); if (x > y) z += x / 60u;
  x = (x * 812239u + y) ^ (y >> 1); y = rotate(y + x, 2u); if (x > y) z += x / 24u;
  x = (x * 585423u + y) ^ (y >> 19); y = rotate(y + x, 14u); if (x > y) z += x / 35u;
  x = (x * 637503u + y) ^ (y >> 28); y = rotate(y + x, 24u); if (x > y) z += x / 9u;
  x = (x * 861189u + y) ^ (y >> 8); y = rotate(y + x, 4u); if (x > y) z += x / 89u;
  x = (x * 69023u + y) ^ (y >> 22); y = rotate(y + x, 26u); if (x > y) z += x / 4u;
  x = (x * 794151u + y) ^ (y >> 22); y = rotate(y + x, 22u); if (x > y) z += x / 15u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k8(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 740629u + y) ^ (y >> 6); y = rotate(y + x, 29u); if (x > y) z += x / 34u;
  x = (x * 707753u + y) ^ (y >> 29); y = rotate(y + x, 28u); if (x > y) z += x / 7u;
  x = (x * 339965u + y) ^ (y >> 16); y = rotate(y + x, 21u); if (x > y) z += x / 35u;
  x = (x * 575797u + y) ^ (y >> 10); y = rotate(y + x, 21u); if (x > y) z += x / 18u;
  x = (x * 312319u + y) ^ (y >> 29); y = rotate(y + x, 12u); if (x > y) z += x / 59u;
  x = (x * 562585u + y) ^ (y >> 9); y = rotate(y + x, 4u); if (x > y) z += x / 56u;
  x = (x * 939271u + y) ^ (y >> 4); y = rotate(y + x, 22u); if (x > y) z += x / 71u;
  x = (x * 69705u + y) ^ (y >> 26); y = rotate(y + x, 13u); if (x > y) z += x / 44u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k9(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 529785u + y) ^ (y >> 22); y = rotate(y + x, 9u); if (x > y) z += x / 60u;
  x = (x * 156563u + y) ^ (y >> 18); y = rotate(y + x, 21u); if (x > y) z += x / 69u;
  x = (x * 125813u + y) ^ (y >> 3); y = rotate(y + x, 15u); if (x > y) z += x / 37u;
  x = (x * 375863u + y) ^ (y >> 1); y = rotate(y + x, 27u); if (x > y) z += x / 14u;
  x = (x * 765393u + y) ^ (y >> 17); y = rotate(y + x, 13u); if (x > y) z += x / 21u;
  x = (x * 308193u + y) ^ (y >> 28); y = rotate(y + x, 4u); if (x > y) z += x / 30u;
  x = (x * 694983u + y) ^ (y >> 18); y = rotate(y + x, 9u); if (x > y) z += x / 89u;
  x = (x * 763159u + y) ^ (y >> 2); y = rotate(y + x, 2u); if (x > y) z += x / 42u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k10(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 727903u + y) ^ (y >> 5); y = rotate(y + x, 17u); if (x > y) z += x / 5u;
  x = (x * 303009u + y) ^ (y >> 26); y = rotate(y + x, 9u); if (x > y) z += x / 3u;
  x = (x * 559907u + y) ^ (y >> 7); y = rotate(y + x, 2u); if (x > y) z += x / 85u;
  x = (x * 747001u + y) ^ (y >> 15); y = rotate(y + x, 17u); if (x > y) z += x / 67u;
  x = (x * 935639u + y) ^ (y >> 23); y = rotate(y + x, 6u); if (x > y) z += x / 25u;
  x = (x * 18989u + y) ^ (y >> 5); y = rotate(y + x, 16u); if (x > y) z += x / 65u;
  x = (x * 15737u + y) ^ (y >> 0); y = rotate(y + x, 9u); if (x > y) z += x / 87u;
  x = (x * 534245u + y) ^ (y >> 20); y = rotate(y + x, 28u); if (x > y) z += x / 92u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k11(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 971041u + y) ^ (y >> 16); y = rotate(y + x, 16u); if (x > y) z += x / 8u;
  x = (x * 729139u + y) ^ (y >> 22); y = rotate(y + x, 25u); if (x > y) z += x / 86u;
  x = (x * 616193u + y) ^ (y >> 19); y = rotate(y + x, 21u); if (x > y) z += x / 40u;
  x = (x * 1009285u + y) ^ (y >> 0); y = rotate(y + x, 5u); if (x > y) z += x / 33u;
  x = (x * 830891u + y) ^ (y >> 27); y = rotate(y + x, 13u); if (x > y) z += x / 28u;
  x = (x * 844521u + y) ^ (y >> 25); y = rotate(y + x, 19u); if (x > y) z += x / 87u;
  x = (x * 664491u + y) ^ (y >> 2); y = rotate(y + x, 21u); if (x > y) z += x / 4u;
  x = (x * 549459u + y) ^ (y >> 5); y = rotate(y + x, 27u); if (x > y) z += x / 23u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k12(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 350453u + y) ^ (y >> 5); y = rotate(y + x, 5u); if (x > y) z += x / 27u;
  x = (x * 743569u + y) ^ (y >> 3); y = rotate(y + x, 0u); if (x > y) z += x / 13u;
  x = (x * 557127u + y) ^ (y >> 16); y = rotate(y + x, 30u); if (x > y) z += x / 74u;
  x = (x * 317383u + y) ^ (y >> 11); y = rotate(y + x, 26u); if (x > y) z += x / 23u;
  x = (x * 890163u + y) ^ (y >> 13); y = rotate(y + x, 9u); if (x > y) z += x / 7u;
  x = (x * 469153u + y) ^ (y >> 14); y = rotate(y + x, 22u); if (x > y) z += x / 11u;
  x = (x * 180007u + y) ^ (y >> 30); y = rotate(y + x, 11u); if (x > y) z += x / 49u;
  x = (x * 344591u + y) ^ (y >> 2); y = rotate(y + x, 2u); if (x > y) z += x / 47u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k13(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 561771u + y) ^ (y >> 19); y = rotate(y + x, 25u); if (x > y) z += x / 38u;
  x = (x * 482997u + y) ^ (y >> 25); y = rotate(y + x, 25u); if (x > y) z += x / 95u;
  x = (x * 677109u + y) ^ (y >> 29); y = rotate(y + x, 3u); if (x > y) z += x / 8u;
  x = (x * 831831u + y) ^ (y >> 10); y = rotate(y + x, 17u); if (x > y) z += x / 57u;
  x = (x * 115685u + y) ^ (y >> 15); y = rotate(y + x, 9u); if (x > y) z += x / 34u;
  x = (x * 431025u + y) ^ (y >> 16); y = rotate(y + x, 0u); if (x > y) z += x / 28u;
  x = (x * 334857u + y) ^ (y >> 16); y = rotate(y + x, 1u); if (x > y) z += x / 45u;
  x = (x * 530107u + y) ^ (y >> 6); y = rotate(y + x, 12u); if (x > y) z += x / 10u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k14(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 460929u + y) ^ (y >> 1); y = rotate(y + x, 23u); if (x > y) z += x / 94u;
  x = (x * 240895u + y) ^ (y >> 20); y = rotate(y + x, 21u); if (x > y) z += x / 95u;
  x = (x * 965647u + y) ^ (y >> 12); y = rotate(y + x, 8u); if (x > y) z += x / 89u;
  x = (x * 543965u + y) ^ (y >> 2); y = rotate(y + x, 26u); if (x > y) z += x / 81u;
  x = (x * 220501u + y) ^ (y >> 20); y = rotate(y + x, 10u); if (x > y) z += x / 19u;
  x = (x * 195285u + y) ^ (y >> 20); y = rotate(y + x, 8u); if (x > y) z += x / 11u;
  x = (x * 424281u + y) ^ (y >> 5); y = rotate(y + x, 22u); if (x > y) z += x / 69u;
  x = (x * 819667u + y) ^ (y >> 19); y = rotate(y + x, 9u); if (x > y) z += x / 63u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k15(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 515827u + y) ^ (y >> 13); y = rotate(y + x, 0u); if (x > y) z += x / 6u;
  x = (x * 567443u + y) ^ (y >> 25); y = rotate(y + x, 17u); if (x > y) z += x / 46u;
  x = (x * 165741u + y) ^ (y >> 1); y = rotate(y + x, 23u); if (x > y) z += x / 53u;
  x = (x * 500201u + y) ^ (y >> 29); y = rotate(y + x, 23u); if (x > y) z += x / 61u;
  x = (x * 19605u + y) ^ (y >> 28); y = rotate(y + x, 29u); if (x > y) z += x / 35u;
  x = (x * 58531u + y) ^ (y >> 23); y = rotate(y + x, 18u); if (x > y) z += x / 59u;
  x = (x * 232801u + y) ^ (y >> 5); y = rotate(y + x, 26u); if (x > y) z += x / 53u;
  x = (x * 323615u + y) ^ (y >> 20); y = rotate(y + x, 1u); if (x > y) z += x / 57u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k16(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 208723u + y) ^ (y >> 20); y = rotate(y + x, 21u); if (x > y) z += x / 17u;
  x = (x * 801029u + y) ^ (y >> 22); y = rotate(y + x, 19u); if (x > y) z += x / 93u;
  x = (x * 493279u + y) ^ (y >> 29); y = rotate(y + x, 30u); if (x > y) z += x / 40u;
  x = (x * 934721u + y) ^ (y >> 8); y = rotate(y + x, 28u); if (x > y) z += x / 65u;
  x = (x * 1020349u + y) ^ (y >> 4); y = rotate(y + x, 22u); if (x > y) z += x / 23u;
  x = (x * 718197u + y) ^ (y >> 23); y = rotate(y + x, 19u); if (x > y) z += x / 60u;
  x = (x * 1025773u + y) ^ (y >> 27); y = rotate(y + x, 16u); if (x > y) z += x / 14u;
  x = (x * 772047u + y) ^ (y >> 27); y = rotate(y + x, 23u); if (x > y) z += x / 53u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k17(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 195643u + y) ^ (y >> 18); y = rotate(y + x, 24u); if (x > y) z += x / 89u;
  x = (x * 1043993u + y) ^ (y >> 4); y = rotate(y + x, 17u); if (x > y) z += x / 13u;
  x = (x * 600267u + y) ^ (y >> 27); y = rotate(y + x, 15u); if (x > y) z += x / 60u;
  x = (x * 297349u + y) ^ (y >> 4); y = rotate(y + x, 2u); if (x > y) z += x / 83u;
  x = (x * 144475u + y) ^ (y >> 23); y = rotate(y + x, 25u); if (x > y) z += x / 23u;
  x = (x * 188423u + y) ^ (y >> 22); y = rotate(y + x, 3u); if (x > y) z += x / 71u;
  x = (x * 127271u + y) ^ (y >> 12); y = rotate(y + x, 27u); if (x > y) z += x / 29u;
  x = (x * 25079u + y) ^ (y >> 8); y = rotate(y + x, 0u); if (x > y) z += x / 36u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k18(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 763785u + y) ^ (y >> 8); y = rotate(y + x, 13u); if (x > y) z += x / 50u;
  x = (x * 988795u + y) ^ (y >> 15); y = rotate(y + x, 8u); if (x > y) z += x / 10u;
  x = (x * 607849u + y) ^ (y >> 5); y = rotate(y + x, 20u); if (x > y) z += x / 96u;
  x = (x * 850305u + y) ^ (y >> 11); y = rotate(y + x, 21u); if (x > y) z += x / 80u;
  x = (x * 981861u + y) ^ (y >> 26); y = rotate(y + x, 9u); if (x > y) z += x / 25u;
  x = (x * 266509u + y) ^ (y >> 14); y = rotate(y + x, 6u); if (x > y) z += x / 60u;
  x = (x * 344859u + y) ^ (y >> 16); y = rotate(y + x, 30u); if (x > y) z += x / 87u;
  x = (x * 293133u + y) ^ (y >> 18); y = rotate(y + x, 21u); if (x > y) z += x / 98u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k19(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 1006627u + y) ^ (y >> 17); y = rotate(y + x, 27u); if (x > y) z += x / 3u;
  x = (x * 382339u + y) ^ (y >> 18); y = rotate(y + x, 15u); if (x > y) z += x / 30u;
  x = (x * 771u + y) ^ (y >> 16); y = rotate(y + x, 26u); if (x > y) z += x / 5u;
  x = (x * 177495u + y) ^ (y >> 17); y = rotate(y + x, 18u); if (x > y) z += x / 40u;
  x = (x * 540099u + y) ^ (y >> 7); y = rotate(y + x, 30u); if (x > y) z += x / 6u;
  x = (x * 18743u + y) ^ (y >> 21); y = rotate(y + x, 29u); if (x > y) z += x / 52u;
  x = (x * 1012775u + y) ^ (y >> 7); y = rotate(y + x, 29u); if (x > y) z += x / 86u;
  x = (x * 488885u + y) ^ (y >> 15); y = rotate(y + x, 23u); if (x > y) z += x / 11u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k20(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 788107u + y) ^ (y >> 27); y = rotate(y + x, 0u); if (x > y) z += x / 84u;
  x = (x * 482643u + y) ^ (y >> 25); y = rotate(y + x, 17u); if (x > y) z += x / 59u;
  x = (x * 455003u + y) ^ (y >> 28); y = rotate(y + x, 4u); if (x > y) z += x / 96u;
  x = (x * 842799u + y) ^ (y >> 24); y = rotate(y + x, 9u); if (x > y) z += x / 60u;
  x = (x * 28865u + y) ^ (y >> 17); y = rotate(y + x, 23u); if (x > y) z += x / 98u;
  x = (x * 421377u + y) ^ (y >> 21); y = rotate(y + x, 21u); if (x > y) z += x / 33u;
  x = (x * 56109u + y) ^ (y >> 5); y = rotate(y + x, 8u); if (x > y) z += x / 56u;
  x = (x * 658193u + y) ^ (y >> 14); y = rotate(y + x, 8u); if (x > y) z += x / 68u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k21(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 260329u + y) ^ (y >> 17); y = rotate(y + x, 11u); if (x > y) z += x / 59u;
  x = (x * 442749u + y) ^ (y >> 27); y = rotate(y + x, 8u); if (x > y) z += x / 50u;
  x = (x * 877751u + y) ^ (y >> 6); y = rotate(y + x, 18u); if (x > y) z += x / 7u;
  x = (x * 446437u + y) ^ (y >> 1); y = rotate(y + x, 13u); if (x > y) z += x / 50u;
  x = (x * 410985u + y) ^ (y >> 16); y = rotate(y + x, 24u); if (x > y) z += x / 52u;
  x = (x * 781105u + y) ^ (y >> 24); y = rotate(y + x, 17u); if (x > y) z += x / 45u;
  x = (x * 959459u + y) ^ (y >> 29); y = rotate(y + x, 27u); if (x > y) z += x / 23u;
  x = (x * 995027u + y) ^ (y >> 6); y = rotate(y + x, 23u); if (x > y) z += x / 73u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k22(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 144503u + y) ^ (y >> 18); y = rotate(y + x, 0u); if (x > y) z += x / 17u;
  x = (x * 1043125u + y) ^ (y >> 30); y = rotate(y + x, 29u); if (x > y) z += x / 53u;
  x = (x * 485913u + y) ^ (y >> 7); y = rotate(y + x, 9u); if (x > y) z += x / 66u;
  x = (x * 939175u + y) ^ (y >> 30); y = rotate(y + x, 9u); if (x > y) z += x / 97u;
  x = (x * 111019u + y) ^ (y >> 19); y = rotate(y + x, 5u); if (x > y) z += x / 83u;
  x = (x * 45831u + y) ^ (y >> 1); y = rotate(y + x, 30u); if (x > y) z += x / 74u;
  x = (x * 847635u + y) ^ (y >> 8); y = rotate(y + x, 0u); if (x > y) z += x / 76u;
  x = (x * 519183u + y) ^ (y >> 7); y = rotate(y + x, 25u); if (x > y) z += x / 94u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k23(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 568827u + y) ^ (y >> 5); y = rotate(y + x, 3u); if (x > y) z += x / 18u;
  x = (x * 866961u + y) ^ (y >> 3); y = rotate(y + x, 15u); if (x > y) z += x / 97u;
  x = (x * 864851u + y) ^ (y >> 1); y = rotate(y + x, 19u); if (x > y) z += x / 17u;
  x = (x * 847433u + y) ^ (y >> 1); y = rotate(y + x, 7u); if (x > y) z += x / 70u;
  x = (x * 388651u + y) ^ (y >> 0); y = rotate(y + x, 21u); if (x > y) z += x / 84u;
  x = (x * 646701u + y) ^ (y >> 14); y = rotate(y + x, 19u); if (x > y) z += x / 30u;
  x = (x * 912321u + y) ^ (y >> 26); y = rotate(y + x, 26u); if (x > y) z += x / 20u;
  x = (x * 5197u + y) ^ (y >> 29); y = rotate(y + x, 12u); if (x > y) z += x / 13u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k24(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 132433u + y) ^ (y >> 22); y = rotate(y + x, 11u); if (x > y) z += x / 11u;
  x = (x * 405863u + y) ^ (y >> 1); y = rotate(y + x, 24u); if (x > y) z += x / 63u;
  x = (x * 387905u + y) ^ (y >> 22); y = rotate(y + x, 11u); if (x > y) z += x / 26u;
  x = (x * 671261u + y) ^ (y >> 2); y = rotate(y + x, 17u); if (x > y) z += x / 56u;
  x = (x * 740537u + y) ^ (y >> 26); y = rotate(y + x, 4u); if (x > y) z += x / 26u;
  x = (x * 494715u + y) ^ (y >> 25); y = rotate(y + x, 23u); if (x > y) z += x / 84u;
  x = (x * 688023u + y) ^ (y >> 13); y = rotate(y + x, 7u); if (x > y) z += x / 9u;
  x = (x * 276585u + y) ^ (y >> 8); y = rotate(y + x, 2u); if (x > y) z += x / 12u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k25(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 46281u + y) ^ (y >> 5); y = rotate(y + x, 20u); if (x > y) z += x / 77u;
  x = (x * 552271u + y) ^ (y >> 16); y = rotate(y + x, 14u); if (x > y) z += x / 65u;
  x = (x * 135033u + y) ^ (y >> 21); y = rotate(y + x, 23u); if (x > y) z += x / 81u;
  x = (x * 665379u + y) ^ (y >> 3); y = rotate(y + x, 23u); if (x > y) z += x / 6u;
  x = (x * 421293u + y) ^ (y >> 29); y = rotate(y + x, 4u); if (x > y) z += x / 35u;
  x = (x * 906313u + y) ^ (y >> 13); y = rotate(y + x, 12u); if (x > y) z += x / 58u;
  x = (x * 345805u + y) ^ (y >> 30); y = rotate(y + x, 12u); if (x > y) z += x / 38u;
  x = (x * 213021u + y) ^ (y >> 12); y = rotate(y + x, 9u); if (x > y) z += x / 56u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k26(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 676667u + y) ^ (y >> 19); y = rotate(y + x, 5u); if (x > y) z += x / 61u;
  x = (x * 302379u + y) ^ (y >> 26); y = rotate(y + x, 13u); if (x > y) z += x / 6u;
  x = (x * 875659u + y) ^ (y >> 17); y = rotate(y + x, 24u); if (x > y) z += x / 60u;
  x = (x * 31007u + y) ^ (y >> 20); y = rotate(y + x, 25u); if (x > y) z += x / 78u;
  x = (x * 33697u + y) ^ (y >> 17); y = rotate(y + x, 0u); if (x > y) z += x / 82u;
  x = (x * 321467u + y) ^ (y >> 19); y = rotate(y + x, 17u); if (x > y) z += x / 95u;
  x = (x * 670555u + y) ^ (y >> 2); y = rotate(y + x, 25u); if (x > y) z += x / 80u;
  x = (x * 415533u + y) ^ (y >> 4); y = rotate(y + x, 22u); if (x > y) z += x / 46u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k27(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 437761u + y) ^ (y >> 11); y = rotate(y + x, 16u); if (x > y) z += x / 56u;
  x = (x * 704035u + y) ^ (y >> 18); y = rotate(y + x, 20u); if (x > y) z += x / 84u;
  x = (x * 77067u + y) ^ (y >> 10); y = rotate(y + x, 17u); if (x > y) z += x / 93u;
  x = (x * 818627u + y) ^ (y >> 5); y = rotate(y + x, 17u); if (x > y) z += x / 40u;
  x = (x * 46805u + y) ^ (y >> 25); y = rotate(y + x, 14u); if (x > y) z += x / 65u;
  x = (x * 868501u + y) ^ (y >> 30); y = rotate(y + x, 17u); if (x > y) z += x / 73u;
  x = (x * 691805u + y) ^ (y >> 27); y = rotate(y + x, 3u); if (x > y) z += x / 94u;
  x = (x * 70461u + y) ^ (y >> 0); y = rotate(y + x, 11u); if (x > y) z += x / 67u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k28(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 774625u + y) ^ (y >> 7); y = rotate(y + x, 22u); if (x > y) z += x / 30u;
  x = (x * 993771u + y) ^ (y >> 9); y = rotate(y + x, 1u); if (x > y) z += x / 38u;
  x = (x * 178241u + y) ^ (y >> 12); y = rotate(y + x, 6u); if (x > y) z += x / 27u;
  x = (x * 964679u + y) ^ (y >> 6); y = rotate(y + x, 6u); if (x > y) z += x / 50u;
  x = (x * 231009u + y) ^ (y >> 14); y = rotate(y + x, 25u); if (x > y) z += x / 25u;
  x = (x * 49787u + y) ^ (y >> 10); y = rotate(y + x, 5u); if (x > y) z += x / 74u;
  x = (x * 65377u + y) ^ (y >> 14); y = rotate(y + x, 12u); if (x > y) z += x / 67u;
  x = (x * 369037u + y) ^ (y >> 11); y = rotate(y + x, 18u); if (x > y) z += x / 63u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k29(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 150039u + y) ^ (y >> 25); y = rotate(y + x, 28u); if (x > y) z += x / 57u;
  x = (x * 73615u + y) ^ (y >> 3); y = rotate(y + x, 30u); if (x > y) z += x / 90u;
  x = (x * 730255u + y) ^ (y >> 18); y = rotate(y + x, 4u); if (x > y) z += x / 88u;
  x = (x * 405615u + y) ^ (y >> 26); y = rotate(y + x, 9u); if (x > y) z += x / 65u;
  x = (x * 861651u + y) ^ (y >> 19); y = rotate(y + x, 29u); if (x > y) z += x / 63u;
  x = (x * 677429u + y) ^ (y >> 5); y = rotate(y + x, 28u); if (x > y) z += x / 37u;
  x = (x * 80423u + y) ^ (y >> 23); y = rotate(y + x, 13u); if (x > y) z += x / 16u;
  x = (x * 107397u + y) ^ (y >> 1); y = rotate(y + x, 1u); if (x > y) z += x / 41u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k30(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 505641u + y) ^ (y >> 18); y = rotate(y + x, 4u); if (x > y) z += x / 29u;
  x = (x * 1023363u + y) ^ (y >> 21); y = rotate(y + x, 4u); if (x > y) z += x / 70u;
  x = (x * 97637u + y) ^ (y >> 20); y = rotate(y + x, 17u); if (x > y) z += x / 16u;
  x = (x * 490715u + y) ^ (y >> 25); y = rotate(y + x, 20u); if (x > y) z += x / 24u;
  x = (x * 9119u + y) ^ (y >> 2); y = rotate(y + x, 27u); if (x > y) z += x / 34u;
  x = (x * 97661u + y) ^ (y >> 8); y = rotate(y + x, 3u); if (x > y) z += x / 96u;
  x = (x * 782085u + y) ^ (y >> 13); y = rotate(y + x, 28u); if (x > y) z += x / 90u;
  x = (x * 1015373u + y) ^ (y >> 10); y = rotate(y + x, 5u); if (x > y) z += x / 26u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k31(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 788185u + y) ^ (y >> 13); y = rotate(y + x, 4u); if (x > y) z += x / 20u;
  x = (x * 661399u + y) ^ (y >> 2); y = rotate(y + x, 30u); if (x > y) z += x / 30u;
  x = (x * 587567u + y) ^ (y >> 21); y = rotate(y + x, 1u); if (x > y) z += x / 22u;
  x = (x * 363387u + y) ^ (y >> 0); y = rotate(y + x, 9u); if (x > y) z += x / 35u;
  x = (x * 292309u + y) ^ (y >> 26); y = rotate(y + x, 7u); if (x > y) z += x / 73u;
  x = (x * 402841u + y) ^ (y >> 20); y = rotate(y + x, 30u); if (x > y) z += x / 16u;
  x = (x * 813293u + y) ^ (y >> 28); y = rotate(y + x, 14u); if (x > y) z += x / 80u;
  x = (x * 990865u + y) ^ (y >> 27); y = rotate(y + x, 10u); if (x > y) z += x / 96u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k32(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 890981u + y) ^ (y >> 14); y = rotate(y + x, 13u); if (x > y) z += x / 7u;
  x = (x * 249179u + y) ^ (y >> 27); y = rotate(y + x, 17u); if (x > y) z += x / 43u;
  x = (x * 322741u + y) ^ (y >> 22); y = rotate(y + x, 21u); if (x > y) z += x / 80u;
  x = (x * 672627u + y) ^ (y >> 8); y = rotate(y + x, 3u); if (x > y) z += x / 28u;
  x = (x * 861907u + y) ^ (y >> 2); y = rotate(y + x, 24u); if (x > y) z += x / 91u;
  x = (x * 457905u + y) ^ (y >> 13); y = rotate(y + x, 12u); if (x > y) z += x / 23u;
  x = (x * 652465u + y) ^ (y >> 25); y = rotate(y + x, 2u); if (x > y) z += x / 91u;
  x = (x * 737195u + y) ^ (y >> 3); y = rotate(y + x, 18u); if (x > y) z += x / 13u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k33(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 412681u + y) ^ (y >> 16); y = rotate(y + x, 26u); if (x > y) z += x / 40u;
  x = (x * 510803u + y) ^ (y >> 24); y = rotate(y + x, 3u); if (x > y) z += x / 18u;
  x = (x * 730097u + y) ^ (y >> 0); y = rotate(y + x, 11u); if (x > y) z += x / 93u;
  x = (x * 982051u + y) ^ (y >> 24); y = rotate(y + x, 27u); if (x > y) z += x / 30u;
  x = (x * 723437u + y) ^ (y >> 11); y = rotate(y + x, 25u); if (x > y) z += x / 15u;
  x = (x * 542191u + y) ^ (y >> 9); y = rotate(y + x, 11u); if (x > y) z += x / 19u;
  x = (x * 785441u + y) ^ (y >> 1); y = rotate(y + x, 15u); if (x > y) z += x / 76u;
  x = (x * 412645u + y) ^ (y >> 5); y = rotate(y + x, 27u); if (x > y) z += x / 10u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k34(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 46393u + y) ^ (y >> 11); y = rotate(y + x, 11u); if (x > y) z += x / 62u;
  x = (x * 399631u + y) ^ (y >> 27); y = rotate(y + x, 16u); if (x > y) z += x / 12u;
  x = (x * 928497u + y) ^ (y >> 29); y = rotate(y + x, 11u); if (x > y) z += x / 50u;
  x = (x * 284605u + y) ^ (y >> 25); y = rotate(y + x, 19u); if (x > y) z += x / 58u;
  x = (x * 236887u + y) ^ (y >> 22); y = rotate(y + x, 26u); if (x > y) z += x / 76u;
  x = (x * 14051u + y) ^ (y >> 23); y = rotate(y + x, 15u); if (x > y) z += x / 46u;
  x = (x * 595335u + y) ^ (y >> 9); y = rotate(y + x, 29u); if (x > y) z += x / 3u;
  x = (x * 509313u + y) ^ (y >> 23); y = rotate(y + x, 30u); if (x > y) z += x / 62u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k35(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 1010169u + y) ^ (y >> 16); y = rotate(y + x, 0u); if (x > y) z += x / 72u;
  x = (x * 283929u + y) ^ (y >> 11); y = rotate(y + x, 30u); if (x > y) z += x / 46u;
  x = (x * 640227u + y) ^ (y >> 18); y = rotate(y + x, 18u); if (x > y) z += x / 14u;
  x = (x * 758247u + y) ^ (y >> 25); y = rotate(y + x, 23u); if (x > y) z += x / 97u;
  x = (x * 1044973u + y) ^ (y >> 21); y = rotate(y + x, 14u); if (x > y) z += x / 78u;
  x = (x * 920011u + y) ^ (y >> 21); y = rotate(y + x, 12u); if (x > y) z += x / 54u;
  x = (x * 981295u + y) ^ (y >> 22); y = rotate(y + x, 1u); if (x > y) z += x / 94u;
  x = (x * 584915u + y) ^ (y >> 13); y = rotate(y + x, 19u); if (x > y) z += x / 30u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k36(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 830619u + y) ^ (y >> 14); y = rotate(y + x, 17u); if (x > y) z += x / 41u;
  x = (x * 656545u + y) ^ (y >> 14); y = rotate(y + x, 0u); if (x > y) z += x / 49u;
  x = (x * 515617u + y) ^ (y >> 27); y = rotate(y + x, 23u); if (x > y) z += x / 21u;
  x = (x * 483441u + y) ^ (y >> 6); y = rotate(y + x, 2u); if (x > y) z += x / 55u;
  x = (x * 727789u + y) ^ (y >> 22); y = rotate(y + x, 27u); if (x > y) z += x / 6u;
  x = (x * 590051u + y) ^ (y >> 13); y = rotate(y + x, 3u); if (x > y) z += x / 67u;
  x = (x * 1019007u + y) ^ (y >> 30); y = rotate(y + x, 22u); if (x > y) z += x / 83u;
  x = (x * 782257u + y) ^ (y >> 14); y = rotate(y + x, 2u); if (x > y) z += x / 44u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k37(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 623997u + y) ^ (y >> 16); y = rotate(y + x, 26u); if (x > y) z += x / 62u;
  x = (x * 584033u + y) ^ (y >> 18); y = rotate(y + x, 3u); if (x > y) z += x / 3u;
  x = (x * 548681u + y) ^ (y >> 29); y = rotate(y + x, 23u); if (x > y) z += x / 20u;
  x = (x * 812111u + y) ^ (y >> 27); y = rotate(y + x, 0u); if (x > y) z += x / 39u;
  x = (x * 540691u + y) ^ (y >> 11); y = rotate(y + x, 20u); if (x > y) z += x / 6u;
  x = (x * 897147u + y) ^ (y >> 25); y = rotate(y + x, 1u); if (x > y) z += x / 38u;
  x = (x * 578663u + y) ^ (y >> 26); y = rotate(y + x, 5u); if (x > y) z += x / 38u;
  x = (x * 179849u + y) ^ (y >> 26); y = rotate(y + x, 23u); if (x > y) z += x / 9u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k38(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 875185u + y) ^ (y >> 5); y = rotate(y + x, 29u); if (x > y) z += x / 3u;
  x = (x * 201235u + y) ^ (y >> 20); y = rotate(y + x, 27u); if (x > y) z += x / 30u;
  x = (x * 321685u + y) ^ (y >> 28); y = rotate(y + x, 27u); if (x > y) z += x / 30u;
  x = (x * 253373u + y) ^ (y >> 8); y = rotate(y + x, 26u); if (x > y) z += x / 44u;
  x = (x * 124107u + y) ^ (y >> 0); y = rotate(y + x, 26u); if (x > y) z += x / 53u;
  x = (x * 456623u + y) ^ (y >> 0); y = rotate(y + x, 19u); if (x > y) z += x / 10u;
  x = (x * 424095u + y) ^ (y >> 20); y = rotate(y + x, 17u); if (x > y) z += x / 30u;
  x = (x * 878205u + y) ^ (y >> 2); y = rotate(y + x, 29u); if (x > y) z += x / 19u;
  r[i] = x + y + z;
}
kernel __attribute__((reqd_work_group_size(32,1,1))) __attribute__((intel_reqd_sub_group_size(32))) void k39(global const uint *a, global uint *r) {
  uint i = get_local_id(0); uint x = a[i], y = a[i + 32], z = 0;
  x = (x * 943249u + y) ^ (y >> 21); y = rotate(y + x, 15u); if (x > y) z += x / 8u;
  x = (x * 487721u + y) ^ (y >> 9); y = rotate(y + x, 23u); if (x > y) z += x / 94u;
  x = (x * 266795u + y) ^ (y >> 9); y = rotate(y + x, 5u); if (x > y) z += x / 91u;
  x = (x * 384747u + y) ^ (y >> 16); y = rotate(y + x, 13u); if (x > y) z += x / 67u;
  x = (x * 659439u + y) ^ (y >> 17); y = rotate(y + x, 19u); if (x > y) z += x / 65u;
  x = (x * 715259u + y) ^ (y >> 11); y = rotate(y + x, 18u); if (x > y) z += x / 41u;
  x = (x * 443907u + y) ^ (y >> 7); y = rotate(y + x, 8u); if (x > y) z += x / 16u;
  x = (x * 646917u + y) ^ (y >> 10); y = rotate(y + x, 17u); if (x > y) z += x / 82u;
  r[i] = x + y + z;
}
