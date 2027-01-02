# A recipe speaks of a room where /usr has everything. Here each package has its own place, so /usr/X is that of whom this
# needs, if one of them has such a file; or Apple's; or else it is where this package will be. And /build is where we are
BEGIN {($room, $out) = @ENV{"room", "out"}; @near = split " ", $ENV{near}}
sub place {
  my ($path) = @_;
  for (@near) {return "$_$path" if -f "$_$path" || $path =~ m{^/include/.} && -d "$_$path"}
  return "/usr$path" if -f "/usr$path";
  return $path if $path =~ m{^/bin/} && -f $path;
  return "$out$path";
}
s{(?<!\.sdk)(/build/out)?/usr(?![\w-])(/[\w./+-]*[\w+-])?}{my ($made, $path) = ($1, $2 // ""); $made ? "$room/out$out$path" : place($path)}ge;
s{(?<![a-z0-9_.)\}])/build(?![\w-])}{$room}g;
