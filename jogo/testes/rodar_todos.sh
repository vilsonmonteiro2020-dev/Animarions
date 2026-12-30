#!/bin/sh
# Roda todos os testes ao mesmo tempo. Sai com erro se algum falhar.
# Uso: sh testes/rodar_todos.sh   (dentro da pasta jogo)
pasta=$(mktemp -d)
for cena in testes/teste_*.tscn; do
	nome=$(basename "$cena" .tscn)
	(timeout 45 godot --headless --fixed-fps 60 "res://$cena" >"$pasta/$nome.log" 2>&1
	echo $? >"$pasta/$nome.codigo") &
done
wait
ruim=0
for codigo in "$pasta"/*.codigo; do
	registro="${codigo%.codigo}.log"
	echo "== $(basename "$registro" .log)"
	grep -E 'FALHA|RESULTADO|ERROR|WARNING|   at:' "$registro"
	[ "$(cat "$codigo")" = 0 ] || ruim=1
done
rm -r "$pasta"
exit $ruim
