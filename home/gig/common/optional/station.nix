# The Ready Room station: the desktop window onto the ship's Computer
# (ready-room, station/src-tauri), installed as `station` for ganoslal and
# merlin, the two hosts with a desktop. The console `rr` is in
# common/core/ready-room.nix on every host; this is the GUI, so it is opt-in.
#
# The package is `station` of the `ready-room` flake input (ready-room
# nix/station.nix). It exists on the input's master only from ready-room
# roll 50 onward: until the input is bumped past that, evaluating a home that
# imports this file fails with "attribute 'station' missing". Run
# `nix flake update ready-room` once roll 50 is promoted.
{
  inputs,
  system,
  ...
}:
{
  home.packages = [ inputs.ready-room.packages.${system}.station ];
}
