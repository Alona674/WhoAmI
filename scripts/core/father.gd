extends RefCounted
const KING := "chess_king"
const BOOK := "greed_book"
const FATHER_QUEST := "Пропавший король"
const SVETIK_QUEST := "Шах и пепел"
static func talk(room) -> void:
	if room.busy:
		return
	room.busy = true
	if await GameState.question_parent(false):
		room.busy = false
		return
	if not GameState.get_flag("living_king_requested") and not (GameState.get_flag("living_king_burned") or GameState.get_flag("living_king_returned")):
		GameState.set_flag("living_king_requested")
		room.diary.add_quest(FATHER_QUEST, "Папа потерял короля. Осмотри шахматный столик справа от дивана.")
		if InventoryManager.has_item(KING):
			room.diary.update_quest(FATHER_QUEST, "Отдай белого короля папе.")
		elif GameState.get_flag("board_seen"):
			room.diary.update_quest(FATHER_QUEST, "Проверь шкаф в спальне, где Миша построил трон Тедди.")
		await room.father_line("Папа", "Пока нёс тебя в спальню, потерял белого короля. Поможешь найти? Маме про нашу партию не говори.")
		await room.father_line("Михаил · про себя", "Он тоже меня нёс? Надо спросить их обоих за ужином." if not GameState.get_flag("kitchen_dinner_finished") else "Опять про то, как он меня нёс. Даже не спросил, как я себя чувствую.")
	var options: Array[Dictionary] = [{"id": "", "text": "Уйти"}]
	if not (GameState.get_flag("living_king_burned") or GameState.get_flag("living_king_returned")) and not InventoryManager.has_item(KING):
		options.push_front({"id": "hint", "text": "Где ты видел короля в последний раз?"})
	if GameState.get_flag("bird_seen") or GameState.get_flag("yard_bird_started"):
		options.push_front({"id": "bird", "text": "Спросить о странной птице"})
	if not (GameState.get_flag("living_king_burned") or GameState.get_flag("living_king_returned")) and InventoryManager.has_item(KING):
		options.push_front({"id": "return_king", "text": "Вернуть папе шахматного короля"})
	if GameState.get_flag("living_king_burned") and not GameState.get_flag("living_father_told_king"):
		options.push_front({"id": "tell_king", "text": "Признаться, что король сгорел"})
	if GameState.get_flag("living_greed_encounter") and not GameState.get_flag("living_father_reassured"):
		options.push_front({"id": "tell_greed", "text": "Рассказать о голосе в камине"})
	var answer: String = await room._pick("Поговорить с папой",options)
	match answer:
		"hint":
			await room.father_line("Папа", "На столике, в твоём кулаке. А на доске кусочек рыжего меха." if not GameState.get_flag("board_seen") else "Проверь трон Тедди в шкафу. И сразу назад. Я запоминаю, сколько тебя нет.")
		"return_king":
			if InventoryManager.remove_item(KING):
				GameState.set_flag("living_king_returned")
				GameState.change_fragment_relationship(-2)
				room.diary.update_quest(FATHER_QUEST, "Михаил вернул шахматного короля.")
				room.diary.complete_quest(FATHER_QUEST)
				room.diary.update_quest(SVETIK_QUEST, "Не вышло. Михаил вернул короля папе.")
				room.diary.complete_quest(SVETIK_QUEST)
				GameState.journal_event("Миша вернул шахматного короля папе, хотя мог его сжечь.")
				await room.father_line("Папа", "Две короткие зарубки, одна длинная. Наш король. Завтра реванш. Скажи маме, ты уже пообещал мне всё утро.")
		"tell_king":
			GameState.set_flag("living_father_told_king")
			await room.father_line("Папа", "Я вырежу другого. Только пообещай, что не станешь играть с ней, пока я работаю.")
		"tell_greed":
			GameState.set_flag("living_father_reassured")
			await room.father_line("Михаил", "Пап, там в камине кто-то был. Страшный.")
			await room.father_line("Папа", "Дай руку. Вот так. Дыши со мной. Стало легче? Хорошо. Запомни, к кому ты прибежал, когда испугался.")
		"bird":
			await room.father_line("Папа", "Ворон. Умеет повторить даже наш стук. Услышишь с улицы два коротких и один длинный, не отвечай. Ты уже дома.")
	room.busy = false
