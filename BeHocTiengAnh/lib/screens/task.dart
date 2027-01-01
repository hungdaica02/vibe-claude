import 'dart:math';
import 'package:flutter/material.dart';
import '../data.dart';
import '../speech.dart' as speech;
import '../state.dart';
import '../tasks.dart';
import '../ui.dart';

const _good = Color(0xFF8EE6A8), _bad = Color(0xFFFFC1B8), _soft = Color(0xFF8A6F98);
const _en = TextStyle(fontFamily: 'Andika', fontSize: 24, height: 1.3, color: ink);

/// Làm lần lượt một bộ câu hỏi nghe, nói, đọc, viết rồi xem kết quả.
class TaskScreen extends StatefulWidget {
  final String title;
  final Color tint;
  final List<Task> Function() make; // gọi lại khi bấm "Tiếp tục" để có bộ câu mới
  final String doneKey; // rỗng nếu không tặng sao
  final void Function(List<Task> asked)? onFinish;
  const TaskScreen({super.key, required this.title, required this.make, this.doneKey = '', this.tint = const Color(0xFFD0B3FF), this.onFinish});
  @override
  State<TaskScreen> createState() => TaskScreenState();
}

class TaskScreenState extends State<TaskScreen> {
  late List<Task> tasks = widget.make();
  int i = 0, score = 0;
  bool? right; // null khi chưa trả lời xong
  bool get finished => i >= tasks.length;
  Task get t => tasks[i];

  @override
  void initState() { super.initState(); _enter(); }
  @override
  void dispose() { if (Sound.enabled) speech.stopHearing(); super.dispose(); }

  void _enter() {
    right = null;
    if (!finished && t.skill == Skill.nghe) Sound.play(t.sound!);
  }

  void answered(bool ok) {
    if (right != null) return;
    Sound.sfx(ok ? 'yes' : 'no');
    setState(() { right = ok; if (ok) score++; });
  }

  void next() {
    Sound.stop();
    setState(() { i++; _enter(); });
    if (!finished) return;
    Sound.sfx('win');
    widget.onFinish?.call(tasks);
    if (widget.doneKey.isNotEmpty && score * 2 >= tasks.length) Progress.instance.complete(widget.doneKey);
  }

  void again() => setState(() { tasks = widget.make(); i = score = 0; _enter(); });

  @override
  Widget build(BuildContext context) => Scene(
        title: widget.title, tint: widget.tint,
        child: tasks.isEmpty
            ? const Center(child: Text('Chưa có câu nào ở phần này.', style: TextStyle(fontSize: 20, color: ink)))
            : finished ? _result() : Column(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(children: [
                    Art(t.skill.art, 30), const SizedBox(width: 6),
                    Text(t.skill.label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ink)),
                    const SizedBox(width: 12),
                    Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(9), child: LinearProgressIndicator(
                        value: i / tasks.length, minHeight: 13, color: pink, backgroundColor: Colors.white))),
                    const SizedBox(width: 12),
                    Text('${i + 1}/${tasks.length}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ink)),
                  ]),
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: ListView(key: ValueKey('task-$i'), padding: const EdgeInsets.fromLTRB(16, 14, 16, 20), children: [
                        switch (t.kind) {
                          Kind.choose => _Choose(key: ObjectKey((t, i)), t, answered),
                          Kind.order => _Order(key: ObjectKey((t, i)), t, answered),
                          Kind.type => _Type(key: ObjectKey((t, i)), t, answered),
                          Kind.speak => _Speak(key: ObjectKey((t, i)), t, answered),
                        },
                      ]),
                    ),
                  ),
                ),
                if (right != null) _verdict(),
              ]),
      );

  Widget _verdict() => Container(
        width: double.infinity, color: right! ? const Color(0xFFE2FAE9) : const Color(0xFFFFEDE9),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Row(children: [
              Art(right! ? 'glowing_star' : 'rabbit_face', 46), const SizedBox(width: 10),
              Expanded(child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 110),
                child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(right! ? 'Đúng rồi!' : 'Đáp án: ${t.answer}', style: const TextStyle(fontSize: 19, height: 1.25, fontWeight: FontWeight.w800, color: ink)),
                  if (t.hint != null && t.kind != Kind.type || t.kind == Kind.type && t.skill == Skill.nghe)
                    Text(t.hint!, style: const TextStyle(fontFamily: 'Andika', fontSize: 16, height: 1.3, color: ink)),
                ])))),
              const SizedBox(width: 10),
              BigButton(i + 1 == tasks.length ? 'Xem điểm' : 'Câu tiếp', onTap: next),
            ]),
          ),
        ),
      );

  Widget _result() {
    final good = score / tasks.length;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var k = 0; k < 3; k++) Opacity(opacity: good >= const [.01, .6, .9][k] ? 1 : .22, child: const Art('glowing_star', 84)),
          ]),
          Text('Đúng $score/${tasks.length} câu', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: pink)),
          Text(good == 1 ? 'Tuyệt vời, đúng hết luôn!' : good >= .5 ? 'Giỏi lắm, cố thêm chút nữa nhé!' : 'Làm lại một lần nữa sẽ nhớ hơn đó!',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, color: ink)),
          const SizedBox(height: 22),
          Wrap(spacing: 14, runSpacing: 14, alignment: WrapAlignment.center, children: [
            BigButton('Tiếp tục', art: 'magic_wand', color: const Color(0xFFB388FF), onTap: again),
            BigButton('Xong', art: 'star', onTap: () {
              final n = Navigator.of(context);
              n.canPop() ? n.pop() : n.pushReplacementNamed('/');
            }),
          ]),
        ]),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final List<Widget> children;
  const _Card(this.children);
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity, margin: const EdgeInsets.only(bottom: 16), padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .85), borderRadius: BorderRadius.circular(28)),
        child: Column(children: children),
      );
}

Widget _prompt(String s, {double size = 24}) => Text(s, textAlign: TextAlign.center, style: _en.copyWith(fontSize: size, fontWeight: FontWeight.w600));

class _Choose extends StatefulWidget {
  final Task t;
  final void Function(bool) done;
  const _Choose(this.t, this.done, {super.key});
  @override
  State<_Choose> createState() => _ChooseState();
}

class _ChooseState extends State<_Choose> {
  String? picked;
  Task get t => widget.t;
  @override
  Widget build(BuildContext context) => Column(children: [
        if (t.passage != null)
          _Card([
            Text(t.passage!, style: _en.copyWith(fontSize: 20, height: 1.45)),
            Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () => Sound.play('tts:${t.passage}'), icon: const Icon(Icons.volume_up_rounded), label: const Text('Nghe đoạn văn'))),
          ]),
        _Card([
          if (t.pic != null) SizedBox(height: 170, child: WordPicture(t.pic!)),
          _prompt(t.prompt),
          if (t.skill == Skill.nghe) Padding(padding: const EdgeInsets.only(top: 12), child: SpeakerButton(size: 70, onTap: () => Sound.play(t.sound!))),
        ]),
        for (final o in t.options)
          Padding(
            padding: const EdgeInsets.only(bottom: 13),
            child: SizedBox(
              key: ValueKey('ans-$o'), width: double.infinity,
              child: Squishy(
                label: o, radius: 20, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                color: picked == null ? Colors.white : o == t.answer ? _good : o == picked ? _bad : Colors.white,
                onTap: picked != null ? null : () { setState(() => picked = o); widget.done(o == t.answer); },
                child: Text(o, textAlign: TextAlign.center, style: _en.copyWith(fontSize: 21)),
              ),
            ),
          ),
      ]);
}

class _Order extends StatefulWidget {
  final Task t;
  final void Function(bool) done;
  const _Order(this.t, this.done, {super.key});
  @override
  State<_Order> createState() => _OrderState();
}

class _OrderState extends State<_Order> {
  final put = <int>[];
  bool sent = false;
  Task get t => widget.t;

  Widget _chip(int k, VoidCallback tap, {Key? key}) => Squishy(
        key: key, label: t.options[k], radius: 18, color: put.contains(k) ? const Color(0xFFFFD6E8) : Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8), onTap: sent ? null : tap, child: Text(t.options[k], style: _en.copyWith(fontSize: 22)));

  @override
  Widget build(BuildContext context) => Column(children: [
        _Card([
          _prompt(t.prompt, size: 21), const SizedBox(height: 14),
          Container(
            constraints: const BoxConstraints(minHeight: 68), width: double.infinity, padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: softPink, borderRadius: BorderRadius.circular(20)),
            child: Wrap(spacing: 8, runSpacing: 10, children: [for (final k in put) _chip(k, () => setState(() => put.remove(k)))]),
          ),
        ]),
        Wrap(spacing: 10, runSpacing: 12, alignment: WrapAlignment.center, children: [
          for (var k = 0; k < t.options.length; k++)
            if (!put.contains(k)) _chip(k, () => setState(() => put.add(k)), key: ValueKey('tok-$k')),
        ]),
        const SizedBox(height: 20),
        if (!sent)
          BigButton('Kiểm tra', onTap: put.length < t.options.length ? null : () {
            setState(() => sent = true);
            Sound.play(t.sound!);
            widget.done(put.map((k) => t.options[k]).join(' ') == t.answer);
          }),
      ]);
}

class _Type extends StatefulWidget {
  final Task t;
  final void Function(bool) done;
  const _Type(this.t, this.done, {super.key});
  @override
  State<_Type> createState() => _TypeState();
}

class _TypeState extends State<_Type> {
  final box = TextEditingController();
  bool sent = false;
  Task get t => widget.t;
  @override
  void dispose() { box.dispose(); super.dispose(); }
  void send() {
    if (sent || box.text.trim().isEmpty) return;
    setState(() => sent = true);
    FocusScope.of(context).unfocus();
    if (t.skill == Skill.viet) Sound.play(t.sound!);
    String flat(String s) => plain(s).replaceAll("'", '');
    widget.done(flat(box.text) == flat(t.answer));
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        _Card([
          _prompt(t.prompt), const SizedBox(height: 10),
          if (t.skill == Skill.nghe) SpeakerButton(size: 70, onTap: () => Sound.play(t.sound!))
          else Text('Gợi ý: ${t.hint}', style: const TextStyle(fontFamily: 'Andika', fontSize: 20, color: _soft)),
          const SizedBox(height: 14),
          TextField(
            controller: box, enabled: !sent, autocorrect: false, enableSuggestions: false, textAlign: TextAlign.center,
            style: _en.copyWith(fontSize: 26), onSubmitted: (_) => send(), onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: 'Gõ vào đây', filled: true, fillColor: softPink,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none)),
          ),
        ]),
        if (!sent) BigButton('Kiểm tra', onTap: box.text.trim().isEmpty ? null : send),
      ]);
}

class _Speak extends StatefulWidget {
  final Task t;
  final void Function(bool) done;
  const _Speak(this.t, this.done, {super.key});
  @override
  State<_Speak> createState() => _SpeakState();
}

class _SpeakState extends State<_Speak> {
  bool busy = false, sent = false;
  String note = '';
  Task get t => widget.t;

  void finish() { if (!sent) { setState(() => sent = true); widget.done(true); } }

  Future<void> listen() async {
    await Sound.stop();
    if (!mounted) return;
    setState(() { busy = true; note = ''; });
    speech.hear((text, error) {
      if (!mounted || sent) return;
      setState(() => busy = false);
      if (error.isNotEmpty) {
        setState(() => note = error.contains('not-allowed') ? 'Micro đang bị chặn. Hãy cho phép micro trong trình duyệt, hoặc đọc to rồi bấm "Mình đọc xong rồi".'
            : error == 'network' ? 'Nhận giọng nói cần có mạng. Hãy thử lại nhé.' : 'Máy chưa nghe rõ, đọc to lại nhé!');
        return;
      }
      if (similarity(text, t.answer) >= .6) return finish();
      Sound.sfx('no');
      setState(() => note = 'Máy nghe thành: "${text.split('|').first}". Nghe mẫu rồi đọc lại nhé!');
    });
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        _Card([
          const Text('Nghe mẫu rồi đọc to', style: TextStyle(fontSize: 18, color: _soft)),
          const SizedBox(height: 8), _prompt(t.prompt, size: t.prompt.length > 40 ? 23 : 30),
          if (t.hint != null) Text(t.hint!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, color: ink)),
          const SizedBox(height: 18),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            SpeakerButton(size: 72, onTap: () => Sound.play(t.sound!)),
            if (speech.canListen) ...[
              const SizedBox(width: 26),
              Squishy(label: 'Bấm để nói', color: busy ? const Color(0xFFF0307F) : const Color(0xFF7E57C2), radius: 72, padding: const EdgeInsets.all(13),
                  onTap: sent ? null : busy ? speech.stopHearing : listen,
                  child: Icon(busy ? Icons.graphic_eq_rounded : Icons.mic_rounded, color: Colors.white, size: 46)),
            ],
          ]),
          const SizedBox(height: 10),
          Text(busy ? 'Máy đang nghe...' : note, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, color: ink)),
        ]),
        if (!sent) BigButton('Mình đọc xong rồi', color: const Color(0xFF4DBFA5), onTap: finish),
      ]);
}

/// Bộ câu hỏi của một bài theo kĩ năng ("ear", "speak"...) hoặc tổng hợp ("quiz").
List<Task> unitTasks(Unit u, String activity, [Random? random]) {
  final r = random ?? Random(), g = grades[u.grade]!;
  final bank = buildBank(Source.unit(u), g.words, r);
  final max = levelFor(u.grade, u.no ~/ 2 + 6);
  return switch (activity) {
    'ear' => pickTasks(bank, 10, max, r, skills: [Skill.nghe]),
    'speak' => pickTasks(bank, 8, max, r, skills: [Skill.noi]),
    'write' => pickTasks(bank, 10, max, r, skills: [Skill.viet]),
    'read' => [for (final x in u.reads) for (final t in bank) if (t.passage == x.text) t,
        ...pickTasks([for (final t in bank) if (t.passage == null) t], 6, max, r, skills: [Skill.doc])],
    _ => pickTasks(bank, 12, max, r),
  };
}
