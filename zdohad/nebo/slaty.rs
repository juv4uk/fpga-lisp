// Шле небо в пам'ять плати й каже оку, які кадри пройти. Наказ і відповідь описані в nebo.sv.
//   rustc -O slaty.rs
//   slaty COM5 L ПЕРШИЙ < film.u8          кадри 192x192 лягають у пам'ять, починаючи з ПЕРШОГО
//   slaty COM5 R ПЕРШИЙ СКІЛЬКИ [ПРОХОДІВ]  рядок на прохід: прохід, лічба, похибка, не влізло, секунди
use std::ffi::c_void;
use std::io::{Read, Write};
use std::os::windows::io::AsRawHandle;
use std::time::{Duration, Instant};

#[link(name = "kernel32")]
extern "system" {
    fn BuildCommDCBA(text: *const u8, dcb: *mut u32) -> i32;
    fn SetCommState(h: *mut c_void, dcb: *const u32) -> i32;
    fn SetCommTimeouts(h: *mut c_void, t: *const u32) -> i32;
    fn PurgeComm(h: *mut c_void, what: u32) -> i32;
}

const FRAME: usize = 36864;
const ROOM: usize = 1820;

fn order(c: u8, a: usize, b: usize, p: usize) -> [u8; 7] {
    let (a, b, p) = ((a as u16).to_le_bytes(), (b as u16).to_le_bytes(), (p as u16).to_le_bytes());
    [c, a[0], a[1], b[0], b[1], p[0], p[1]]
}

// Рядок із 36 знаків або помилка, коли плата мовчить надто довго.
fn answer(port: &mut std::fs::File, wait: Duration) -> Result<Vec<u8>, String> {
    let (mut line, mut b, begun) = (Vec::new(), [0u8; 1], Instant::now());
    while begun.elapsed() < wait {
        if port.read(&mut b).map_err(|e| e.to_string())? == 1 {
            if b[0] == b'\n' {
                if line.len() == 36 { return Ok(line); }
                return Err(format!("зіпсований рядок: {}", String::from_utf8_lossy(&line)));
            }
            line.push(b[0]);
        }
    }
    Err("плата мовчить".into())
}

fn hex(line: &[u8], from: usize, many: usize) -> Result<u64, String> {
    let s = std::str::from_utf8(&line[from..from + many]).map_err(|e| e.to_string())?;
    u64::from_str_radix(s, 16).map_err(|e| e.to_string())
}

fn work() -> Result<(), String> {
    let a: Vec<String> = std::env::args().skip(1).collect();
    let num = |i: usize| -> Result<usize, String> { a.get(i).ok_or("бракує числа")?.parse().map_err(|_| "не число".into()) };
    if a.len() < 3 { return Err("slaty COM5 L ПЕРШИЙ < film.u8  або  slaty COM5 R ПЕРШИЙ СКІЛЬКИ [ПРОХОДІВ]".into()); }
    let first = num(2)?;
    let mut port = std::fs::OpenOptions::new().read(true).write(true).open(format!(r"\\.\{}", a[0])).map_err(|e| e.to_string())?;
    let h = port.as_raw_handle() as *mut c_void;
    let mut dcb = [0u32; 7]; // DCB, 28 байтів
    dcb[0] = 28;
    let t = [20u32, 0, 20, 0, 0]; // читання вертається за 20 мс, запис чекає скільки треба
    unsafe {
        if BuildCommDCBA(b"baud=3000000 parity=N data=8 stop=1\0".as_ptr(), dcb.as_mut_ptr()) == 0
            || SetCommState(h, dcb.as_ptr()) == 0 || SetCommTimeouts(h, t.as_ptr()) == 0 { return Err("порт не налаштувався".into()); }
        PurgeComm(h, 0xF);
    }
    match a[1].as_str() {
        "L" => {
            let mut film = Vec::new();
            std::io::stdin().lock().read_to_end(&mut film).map_err(|e| e.to_string())?;
            let many = film.len() / FRAME;
            if many == 0 || film.len() % FRAME != 0 || first + many > ROOM { return Err(format!("кадрів має бути цілих від 1 до {}", ROOM - first.min(ROOM))); }
            let sum = film.iter().fold(0u32, |s, &b| s.wrapping_mul(5).wrapping_add(b as u32));
            let begun = Instant::now();
            port.write_all(&order(b'L', first, many, 0)).map_err(|e| e.to_string())?;
            for part in film.chunks(4096) { port.write_all(part).map_err(|e| e.to_string())?; }
            let line = answer(&mut port, Duration::from_secs(5))?;
            let took = begun.elapsed().as_secs_f64();
            if hex(&line, 1, 4)? != many as u64 || hex(&line, 5, 8)? != sum as u64 { return Err("у дорозі щось загубилося, пам'яті не вірити".into()); }
            println!("кадрів {} за {:.1} с, {:.0} КБ/с, лічба збіглася", many, took, film.len() as f64 / took / 1000.0);
        }
        "R" => {
            let many = num(3)?;
            let passes = if a.len() > 4 { num(4)? } else { 1 };
            if many < 3 || first + many > ROOM || passes < 1 || passes > 65535 { return Err("кадрів від 3, разом не більше за 1820".into()); }
            port.write_all(&order(b'R', first, many, passes)).map_err(|e| e.to_string())?;
            let wait = Duration::from_millis(3000 + many as u64 * 8);
            let mut before = 0.0;
            for _ in 0..passes {
                let line = answer(&mut port, wait)?;
                let now = hex(&line, 26, 10)? as f64 / 5e7;
                println!("{} {} {} {} {:.3}", hex(&line, 1, 4)?, hex(&line, 5, 8)?, hex(&line, 13, 12)?, hex(&line, 25, 1)?, now - before);
                before = now;
            }
        }
        _ => return Err("наказ L або R".into()),
    }
    Ok(())
}

fn main() {
    if let Err(e) = work() { eprintln!("{e}"); std::process::exit(1); }
}
