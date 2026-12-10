#!/bin/fish

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Final touch of the installation: symlink the repo's .config into ~/.config.
#
# Safe to re-run. A config that already links into this repo is relinked,
# a dangling link is dropped, and only what would really collide with the
# repo (a real file, or a link elsewhere) is moved aside, to <name>.bkp-<time>.
# STOW_TARGET overrides ~/.config (for testing).
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

set repo (realpath (dirname (status filename))/..)
set target (set -q STOW_TARGET; and echo $STOW_TARGET; or echo ~/.config)
set stamp (date +%Y%m%d-%H%M%S)
mkdir -p $target

function move_aside -a path
    echo "backing up $path -> $path.bkp-$stamp"
    mv $path $path.bkp-$stamp
end

# Top-level links. Dangling ones go; ones into this repo go too, since stow
# relinks them and refuses links it did not make itself (an absolute one, say);
# foreign ones are moved aside.
for src in $repo/.config/*
    set dst $target/(basename $src)
    test -L $dst; or continue
    if not test -e $dst
        echo "removing dangling link $dst"
        rm $dst
    else if string match -q -- "$repo/*" (realpath $dst)
        rm $dst
    else
        move_aside $dst
    end
end

# Whatever stow still refuses to replace, file by file.
for line in (stow -d $repo -t $target -n --restow .config 2>&1)
    set hit (string match -r -g -- 'existing target (?:is .*?: )?(\S+)' $line)
    test -n "$hit"; and move_aside $target/$hit
end

stow -d $repo -t $target --restow -v .config; or exit 1

if set -q HYPRLAND_INSTANCE_SIGNATURE; and test "$target" = ~/.config
    hyprctl reload
end
