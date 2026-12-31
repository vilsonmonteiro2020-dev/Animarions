#!/bin/sh
# Roda os testes em paralelo, começando pelos demorados, para nenhum estourar o tempo por falta de máquina. Sai com erro se algum falhar.
# Uso: sh testes/rodar_todos.sh   (dentro da pasta jogo)
pasta=$(mktemp -d)
export pasta
(ls testes/teste_fase2_hospital.tscn testes/teste_fase5_*.tscn testes/teste_*.tscn) | awk '!v[$0]++' | xargs -P $(($(nproc) * 3 / 2)) -I{} sh -c '
	nome=$(basename "{}" .tscn)
	timeout 90 godot --headless --fixed-fps 60 "res://{}" >"$pasta/$nome.log" 2>&1
	echo $? >"$pasta/$nome.codigo"'
ruim=0
for codigo in "$pasta"/*.codigo; do
	registro="${codigo%.codigo}.log"
	echo "== $(basename "$registro" .log)"
	grep -E 'FALHA|RESULTADO|ERROR|WARNING|   at:' "$registro"
	[ "$(cat "$codigo")" = 0 ] || ruim=1
done
rm -r "$pasta"
exit $ruim
