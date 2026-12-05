<?php
$vals = [0x7fffffff, 0x80000000, 0xffffffff, 0x100000000, -1];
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
  }
}
echo "sum=", array_sum($r), " n=", count($r), "\n";
