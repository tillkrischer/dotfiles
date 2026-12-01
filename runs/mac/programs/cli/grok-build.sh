install_grok_build() {
  install_raw_binary \
    "grok-build" \
    "2.0.6" \
    "https://x.ai/cli/unified/agent-host-2.0.6-macos-aarch64" \
    "32e4ea936bfbe4465b8bc8dc663e8c48c10f80b0496afb54bc323d15aaf1c2cd" \
    "agent-host"
  link_bin "$LOCAL_DIR/opt/grok-build-2.0.6/agent-host" "grok"
}
