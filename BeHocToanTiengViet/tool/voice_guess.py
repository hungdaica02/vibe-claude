"""Ước lượng mốc thời gian từng từ khi giọng đọc không cho mốc thật."""
PAUSE, PAUSE_DOT = 1.5, 3  # chỉnh theo 68 file có mốc thật: lệch trung bình 0,11 giây


def guess(text, length, head, tail):
    """Mốc bắt đầu (phần trăm giây) của từng từ; [length], [head], [tail] tính bằng phần trăm giây."""
    words, at, t = text.split(), [], 0
    for w in words:
        at.append(t)
        n = w.strip('.,?!')
        t += (1 + .06 * len(w)) * (len(w) if n.isdigit() and len(n) > 1 else 1) + (PAUSE_DOT if w[-1] in '.?!:' else PAUSE if w[-1] in ',;' else 0)
    t -= PAUSE_DOT if words[-1][-1] in '.?!:' else 0
    return [round(head + x * (length - head - tail) / t) for x in at]
