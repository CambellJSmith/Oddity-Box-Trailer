cd "$(dirname "$0")"
bash render.sh short > build/short.log 2>&1; bash finish.sh short >> build/short.log 2>&1
bash render.sh long > build/long.log 2>&1; bash finish.sh long >> build/long.log 2>&1
echo ALLDONE >> build/long.log
