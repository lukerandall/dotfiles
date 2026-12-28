# Generate completions when first requested, not on every shell startup.
if command -q jj
    COMPLETE=fish jj | source
end
