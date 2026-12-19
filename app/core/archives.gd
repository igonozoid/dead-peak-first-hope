extends RefCounted
## Os 24 Arquivos Soviéticos (PRD §3, CANON.md): fitas, fichas e relatórios do
## Projeto Grib espalhados pela subida, 4 por trecho, quase sempre no alto de
## um salto. 20 ou mais liberam o final verdadeiro.

const PER_STRETCH := 4
const TRUE_ENDING_AT := 20

## [id, tipo, título, texto]. O id é "trecho-n".
const LIST := [
	["1-1", "Fita", "Fita 01 — Boas-vindas", "Bem-vindo ao Complexo Kholodny. Lembre-se: o que acontece no Setor 4 fica no Setor 4."],
	["1-2", "Ficha", "Ficha de transporte", "Carga refrigerada, 14 caixas, origem: permafrost do Vale Norte. Não abrir abaixo de -20 °C."],
	["1-3", "Relatório", "Relatório 1986-03", "A amostra G-0 voltou a crescer depois de 40 mil anos congelada. O professor Orlov chamou de Grib, cogumelo."],
	["1-4", "Fita", "Fita 02 — O rádio", "O transmissor de 4625 kHz repete as coordenadas sozinho. Se alguém ouvir isto, o Setor 4 ainda está de pé."],
	["2-1", "Ficha", "Ficha médica 117", "Cobaia 117: febre, pupilas dilatadas, fome que não passa. Morde as grades. Recusa comida cozida."],
	["2-2", "Relatório", "Relatório 1986-05", "O fungo não mata o hospedeiro: ele o dirige. Os esporos procuram calor e movimento."],
	["2-3", "Fita", "Fita 03 — Orlov", "Orlov acredita que alguns de nós são imunes. Ele chama de marcador K. Ninguém da equipe acredita nele."],
	["2-4", "Ficha", "Ordem de serviço", "Trocar os filtros das saídas de ar do Setor 2. URGENTE. Os filtros antigos estão cobertos de pó âmbar."],
	["3-1", "Relatório", "Relatório 1986-07", "Os animais da serra começaram a mudar. Lobos vistos a 200 m da cerca, de dia, sem medo dos holofotes."],
	["3-2", "Fita", "Fita 04 — A cerca", "Dobramos a guarda na cerca. Os soldados juram que os infectados aprendem o horário da ronda."],
	["3-3", "Ficha", "Ficha médica 204", "Técnica Sokolova, exposta no Setor 2. 72 horas sem sintomas. Sangue enviado ao laboratório de Orlov."],
	["3-4", "Relatório", "Relatório 1986-08", "Sokolova é imune. O marcador K existe. A imunidade é rara, recessiva, talvez 1 em cada 40 mil."],
	["4-1", "Fita", "Fita 05 — Incidente", "Alarme no Setor 2. Repito: alarme no Setor 2. A contenção falhou. Fechem as portas corta-fogo."],
	["4-2", "Ficha", "Lista de evacuação", "Evacuar 312 pessoas pela estrada da serra. Rota alternativa pela floresta, se a estrada cair."],
	["4-3", "Relatório", "Relatório 1986-09", "O complexo foi selado. A equipe de Orlov ficou dentro, por escolha. As amostras de imunidade estão no Setor 4."],
	["4-4", "Fita", "Fita 06 — Sokolova", "Se você está ouvindo, talvez seja como eu. O fungo não te quer. Suba. Termine o que começamos."],
	["5-1", "Ficha", "Mapa do perímetro", "Portão principal: aço de 40 cm, trava hidráulica. Abre só com energia. O gerador fica no subsolo."],
	["5-2", "Relatório", "Relatório 1987-01", "A neve não para. Os esporos dormem no frio, mas não morrem. No degelo, voltam todos de uma vez."],
	["5-3", "Fita", "Fita 07 — Os soldados", "Os guardas que ficaram do lado de fora ainda andam em formação. Ainda batem continência para o portão."],
	["5-4", "Ficha", "Ficha médica 001", "Professor Orlov: infectado. Pediu para ser trancado no Setor 3. Deixou as anotações no cofre do Setor 4."],
	["6-1", "Relatório", "Relatório 1987-04", "O degelo chegou cedo. Se os esporos saírem do vale, vão para o mundo inteiro com o vento."],
	["6-2", "Fita", "Fita 08 — O cofre", "Código do cofre: a frequência do rádio. Dentro, a sequência completa do marcador K e o soro de Sokolova."],
	["6-3", "Ficha", "Ordem final", "Se o complexo cair, transmitir os dados de imunidade em onda curta até a bateria acabar."],
	["6-4", "Relatório", "Relatório confidencial", "Plano Zênite: espalhar o soro pela estratosfera, num foguete. Aprovado. Adiado. Esquecido."],
]


static func ids() -> Array:
	return LIST.map(func(a: Array) -> String: return a[0])


static func of_stretch(stretch_id: String) -> Array:
	return LIST.filter(func(a: Array) -> bool: return String(a[0]).begins_with(stretch_id + "-"))


static func get_entry(id: String) -> Array:
	for a: Array in LIST:
		if a[0] == id:
			return a
	return []


static func is_valid(id: String) -> bool:
	return not get_entry(id).is_empty()
