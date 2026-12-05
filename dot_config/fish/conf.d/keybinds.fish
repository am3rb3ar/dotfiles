# Override ctrl+v from clipboard paste to open editor
bind -e -M insert ctrl-v
bind -M insert ctrl-v edit_command_buffer
# Keep alt+v as well for consistency
bind -M insert alt-v edit_command_buffer


# fzf.fish: its conf.d/fzf.fish installs the default bindings; re-run with custom keys.
# (kept here, not in the plugin's file, so `fisher update` can't overwrite it)
if functions -q fzf_configure_bindings
    fzf_configure_bindings --variables=shift-ctrl-r --history=shift-ctrl-h
end
