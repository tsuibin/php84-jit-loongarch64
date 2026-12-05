<?php
function run32() {
$vals = [0x7fffffff, 0x80000000, 0xffffffff, 0x100000000, -1, -2147483648, 0];
$r = [];
foreach ($vals as $a) {
  foreach ($vals as $b) {
    $r[] = $a + $b;
    $r[] = $a - $b;
    $r[] = $a * $b;
    $r[] = $a & $b;
    $r[] = $a | $b;
    $r[] = $a ^ $b;
    $r[] = $a << 3;
    $r[] = $a >> 3;
    $r[] = ($a < $b) ? 1 : 0;
    $r[] = ($a < 0) ? 1 : 0;
    $r[] = (($a & 0xffffffff) < ($b & 0xffffffff)) ? 1 : 0;
    $r[] = $a % 8192;
    if ($b != 0) $r[] = $a % $b;
  }
  $r[] = $a << 31;
  $r[] = $a << 32;
  $r[] = $a >> 31;
  $r[] = $a >> 63;
}
return md5(serialize($r));
}
for($j=0;$j<20;$j++) run32();
echo run32(), "\n";
