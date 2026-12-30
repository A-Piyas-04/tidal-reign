# go.sh names [ao] : rebuild geometry and export for previews
cd /f/my-own-games/Tidebreak; W=tools/art/characters/work
for n in $1; do (python tools/art/characters/build_hero.py $W $n > $W/$n.log 2>&1; tail -n 1 $W/$n.log
 [ "$2" = ao ] && tools/blender/blender.exe -b --python tools/art/characters/bake_ao.py -- $W/${n}_build.pkl > $W/$n.ao.log 2>&1
 python tools/art/characters/export_hero.py $W/${n}_build.pkl $W/${n}_raw.glb) & done; wait
