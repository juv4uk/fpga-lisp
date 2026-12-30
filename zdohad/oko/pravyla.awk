# Бере з next.anu самі правила однієї точки й дописує до них друк: так звіряємо зі справжнім текстом, а не з копією.
/^(use|mod|const (SIDE|POINTS|ONE|RATE))/ { if ($0 !~ /argument_byte|sight|write_stdout|u32_from/) print; next }
/^struct Pictures|^#\[derive|^struct Piece/ { print; next }
/^fn (inside|point|learn|kind)\(/ { on = 1 }
on { print } on && /^}/ { on = 0; print "" }
