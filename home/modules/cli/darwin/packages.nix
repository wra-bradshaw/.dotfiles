{ pkgs, ... }:
{
  home.packages = with pkgs; [
    container
    apfel-llm
    codex
    karagoz-mcp
    ngrok
    openconnect
    snap
    ical
    claude-code
  ];
}
