# Why: modules/AGENTS.md#anything-at-all
{ ... }:
{
  # devenv works without its own download cache, so don't trust an extra one.
  programs.nixarchy.services.devenv.binaryCache = false;
}
