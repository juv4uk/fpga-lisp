// One job for three workers: the processor, the graphics card and the board, all with the same function of the same Anu program.
//   razom PROGRAM.exe COM5 FIRST STEP COUNT [WHO]     WHO: letters of p, k, b (processor, card, board); all three by default
// Whoever is free takes the next piece, as long as it is fast itself: the faster the worker, the longer the piece. At the end each
// does again a piece which another has done, and the two must agree. PROGRAM is built from examples/together/gears.anu of anu.
use std::ffi::c_void; use std::io::{Read, Write}; use std::os::windows::io::AsRawHandle; use std::process::Command; use std::sync::Mutex; use std::time::{Duration, Instant};
#[link(name = "kernel32")] extern "system" { fn BuildCommDCBA(text: *const u8, dcb: *mut u32) -> i32; fn SetCommState(h: *mut c_void, dcb: *const u32) -> i32; fn SetCommTimeouts(h: *mut c_void, t: *const u32) -> i32; fn PurgeComm(h: *mut c_void, what: u32) -> i32; }
type Answer = [u64; 5]; // sum, sum weighted by place, stops, the least answer, its place; the last two are NONE where nobody looks for it
const NONE: u64 = u32::MAX as u64;
type Ask = (u32, u32, u32); // start, step, count

fn program(exe: &str, place: &str, q: Ask) -> Answer {
    let out = Command::new(exe).args([place, &q.0.to_string(), &q.1.to_string(), &q.2.to_string()]).output().expect("program");
    assert!(out.status.success(), "worker {place} stopped at {q:?}, {}: {}", out.status, String::from_utf8_lossy(&out.stderr));
    let text = String::from_utf8_lossy(&out.stdout).into_owned(); let n: Vec<u64> = text.split_whitespace().map(|w| w.parse().unwrap()).collect();
    let least = |i: usize| n.get(i).copied().unwrap_or(NONE); [n[0], n[1], n[2], least(4), least(5)]
}
fn open(name: &str) -> std::fs::File {
    let port = std::fs::OpenOptions::new().read(true).write(true).open(format!(r"\\.\{name}")).expect("board"); let h = port.as_raw_handle() as *mut c_void;
    let mut dcb = [0u32; 7]; dcb[0] = 28; let to = [20u32, 0, 20, 0, 0];
    unsafe { assert!(BuildCommDCBA(b"baud=3000000 parity=N data=8 stop=1\0".as_ptr(), dcb.as_mut_ptr()) != 0 && SetCommState(h, dcb.as_ptr()) != 0 && SetCommTimeouts(h, to.as_ptr()) != 0); PurgeComm(h, 15); }
    port
}
fn board(port: &mut std::fs::File, q: Ask) -> Answer {
    let o: Vec<u8> = [q.0, q.1, q.2].iter().flat_map(|x| x.to_le_bytes()).collect(); port.write_all(&o).unwrap();
    let (t, mut l, mut b) = (Instant::now(), vec![], [0u8; 64]);
    while l.last() != Some(&10) { assert!(t.elapsed() < Duration::from_secs(60), "board silent"); let n = port.read(&mut b).unwrap(); l.extend(&b[..n]); }
    assert!(l.len() == 49 || l.len() == 65, "board garbled"); let g = |i: usize, m: usize| u64::from_str_radix(std::str::from_utf8(&l[i..i + m]).unwrap(), 16).unwrap();
    let least = |i: usize| if l.len() == 65 { g(i, 8) } else { NONE }; [g(0, 16), g(16, 8), g(24, 8), least(48), least(56)]
}
struct Piece { from: u64, count: u64, by: usize, answer: Option<Answer>, again: bool }
struct Table { next: u64, pieces: Vec<Piece>, rate: [f64; 3], did: [u64; 3], checked: [usize; 3], ready: f64 }

fn main() {
    // A worker that fails ends the whole job: otherwise the others would wait for it.
    let said = std::panic::take_hook(); std::panic::set_hook(Box::new(move |why| { said(why); std::process::exit(1) }));
    let mut a: Vec<String> = std::env::args().collect(); a[1] = std::fs::canonicalize(&a[1]).expect("program").to_string_lossy().into_owned(); let n: Vec<u64> = a[3..6].iter().map(|s| s.parse().unwrap()).collect();
    let (first, step, count) = (n[0], n[1], n[2]); let who = a.get(6).cloned().unwrap_or("pkb".into()); let names = ["processor", "card", "board"];
    let ask = |from: u64, count: u64| -> Ask { (((first + from * step) % (1 << 32)) as u32, step as u32, count as u32) };
    let table = Mutex::new(Table { next: 0, pieces: vec![], rate: [0.0; 3], did: [0; 3], checked: [0; 3], ready: 0.0 });
    let begun = Instant::now();
    std::thread::scope(|s| for w in 0..3 {
        if !who.contains(["p", "k", "b"][w]) { continue; }
        let (table, ask, a, who) = (&table, &ask, &a, &who);
        s.spawn(move || {
            let mut port = if w == 2 { Some(open(&a[2])) } else { None };
            let mut work = |from: u64, count: u64| { let q = ask(from, count); match w { 0 => program(&a[1], "0", q), 1 => program(&a[1], "1", q), _ => board(port.as_mut().unwrap(), q) } };
            loop {
                let (i, from, size) = { let mut t = table.lock().unwrap(); let left = count - t.next; if left == 0 { break; }
                    // Small pieces until it is known how fast everyone is. Then a fair part of a half of what is left, all of its part near the end.
                    let end = left as f64 / t.rate.iter().sum::<f64>().max(1.0);
                    let unknown = (0..3).any(|v| who.contains(["p", "k", "b"][v]) && t.rate[v] == 0.0);
                    let size = if unknown { [1 << 24, 1 << 27, 1 << 23][w] } else { (t.rate[w] * if end > 0.6 { end / 2.0 } else { end }) as u64 };
                    let size = size.clamp(1 << 20, u32::MAX as u64).min(left); let from = t.next; t.next += size;
                    t.pieces.push(Piece { from, count: size, by: w, answer: None, again: false }); (t.pieces.len() - 1, from, size) };
                let clock = Instant::now(); let y = work(from, size); let mut t = table.lock().unwrap();
                t.rate[w] = size as f64 / clock.elapsed().as_secs_f64(); t.pieces[i].answer = Some(y); t.did[w] += size; t.ready = begun.elapsed().as_secs_f64();
            }
            // One check each, of the smallest piece that another has done.
            loop {
                let (from, size, by, want) = { let mut t = table.lock().unwrap();
                    let found = (0..t.pieces.len()).filter(|&i| { let p = &t.pieces[i]; !p.again && p.by != w && p.answer.is_some() }).min_by_key(|&i| t.pieces[i].count);
                    match found { Some(i) => { let p = &mut t.pieces[i]; p.again = true; (p.from, p.count, p.by, p.answer.unwrap()) } None if t.pieces.iter().any(|p| p.answer.is_none()) => { drop(t); std::thread::sleep(Duration::from_millis(20)); continue; } None => break } };
                let y = work(from, size); assert!(y == want, "from {from}, {size}: {} says {y:?}, {} {want:?}", names[w], names[by]); table.lock().unwrap().checked[w] += 1; break;
            }
        });
    });
    // The weight is the place in the whole job, so the sums do not depend on who took what.
    let t = table.into_inner().unwrap(); let mut all = [0u64; 3]; let mut least = (NONE, 0u64);
    for p in &t.pieces { let y = p.answer.unwrap(); all[0] += y[0]; all[1] = (all[1] + y[1] + 2 * p.from % (1 << 32) * (y[0] % (1 << 32)) % (1 << 32)) % (1 << 32); all[2] += y[2]; if y[3] != NONE { least = least.min((y[3], p.from + y[4])); } }
    for w in 0..3 { if t.did[w] > 0 { println!("{}: {:.1} % of the work in {} pieces, {} of another's checked and the same", names[w], 100.0 * t.did[w] as f64 / count as f64, t.pieces.iter().filter(|p| p.by == w).count(), t.checked[w]); } }
    println!("{count} answers in {:.2} s, {:.1} million a second; sums {all:?}", t.ready, count as f64 / t.ready / 1e6);
    if least.0 != NONE { println!("the least answer {}, of the question {}", least.0, (first + least.1 % (1 << 32) * step) % (1 << 32)); }
}
