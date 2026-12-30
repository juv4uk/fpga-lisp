# Бере з next.anu самі правила однієї точки й дописує до них друк: так звіряємо зі справжнім текстом, а не з копією.
# Плата ділить небо на 9 шматків поруч, а next.anu вже на 16 внапуск, тому обхід шматків тут свій.
/^(use|mod|const (SIDE|POINTS|ONE|RATE))/ { if ($0 !~ /argument_byte|sight|write_stdout|u32_from/) print; next }
/^struct Pictures|^#\[derive|^struct Piece/ { print; next }
/^fn (inside|point|kind)\(/ { on = 1 }
on { print } on && /^}/ { on = 0; print "" }
END {
    print "fn learn(q: u32, p: &Pictures, m: &mut Piece) {"
    print "    let n: usize = usize_from_u32(q);"
    print "    let mut at: usize = 0usize;"
    print "    while at < 4096usize {"
    print "        let i: usize = (n / 3usize * 64usize + at / 64usize) * SIDE + n % 3usize * 64usize + at % 64usize;"
    print "        if inside(i) { point(p, m, i, at); }"
    print "        at += 1usize;"
    print "    }"
    print "}"
    print ""
}
