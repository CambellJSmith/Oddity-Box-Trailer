extends "res://_trailer_bot_base.gd"
# Kwizz: pick Easy, then type answers into the free-input box at a quick human
# pace (mostly correct, the odd miss), submitting each with Enter. After a
# few answers the round timer is cut short to show the round results and the
# next question.
func play() -> void:
	await wait(40)
	var main := scene()
	main.call("_on_easy_pressed")
	await wait(30)
	var t := 0
	var round_answers := 0
	var order: Array = []
	var last_q = null
	while t < secs(34):
		var q = main._quiz_manager.get_current_question()
		if main._round_active and q:
			if q != last_q:
				last_q = q
				order = q.answers.duplicate()
				order.shuffle()
			var text: String
			if rng.randf() < 0.12 or order.is_empty():
				text = ["bananas", "uhh", "mars"][rng.randi() % 3]
			else:
				text = str(order.pop_back().display_name).to_lower()
			var box: LineEdit = main._answer_input
			box.text = ""
			for ch in text:
				box.text += ch
				box.caret_column = box.text.length()
				var w := rng.randi_range(2, 4)
				await wait(w); t += w
			await wait(6); t += 6
			main.call("_submit_current_answer")
			round_answers += 1
			await wait(14); t += 14
			if round_answers >= 6:
				main._round_timer.stop()
				main.call("_on_round_timer_timeout")
				await wait(75); t += 75
				main.call("_on_next_pressed")
				round_answers = 0
				await wait(20); t += 20
		else:
			await wait(1); t += 1
