// One job for three workers: the processor, the graphics card and the board, all with the same function of the same Anu program.
//   razom PROGRAM.exe COM5 FIRST STEP COUNT BLOCK [WHO]     WHO: letters of p, k, b (processor, card, board); all three by default
// The questions are cut into blocks; whoever is free takes the next one. When the blocks are out, each worker that is free does
// again a block which another has done, and the two must agree. PROGRAM is built from examples/together/gears.anu of anu.
use std::ffi::c_void; use std::io::{Read, Write}; use std::os::windows::io::AsRawHandle; use std::process::Command; use std::sync::Mutex; use std::time::{Duration, Instant};
#[link(name = "kernel32")] extern "system" { fn BuildCommDCBA(text: *const u8, dcb: *mut u32) -> i32; fn SetCommState(h: *mut c_void, dcb: *const u32) -> i32; fn SetCommTimeouts(h: *mut c_void, t: *const u32) -> i32; fn PurgeComm(h: *mut c_void, what: u32) -> i32; }
type Answer = [u64; 3]; // sum, sum weighted by place, stops
type Ask = (u32, u32, u32); // start, step, count

fn program(exe: &str, place: &str, q: Ask) -> Answer {
    let out = Command::new(exe).args([place, &q.0.to_string(), &q.1.to_string(), &q.2.to_string()]).output().expect("program");
    assert!(out.status.success(), "worker {place} stopped: {}", String::from_utf8_lossy(&out.stderr));
    let text = String::from_utf8_lossy(&out.stdout).into_owned(); let n: Vec<u64> = text.split_whitespace().map(|w| w.parse().unwrap()).collect();
    [n[0], n[1], n[2]]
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
    assert!(l.len() == 49, "board garbled"); let g = |i: usize, m: usize| u64::from_str_radix(std::str::from_utf8(&l[i..i + m]).unwrap(), 16).unwrap();
    [g(0, 16), g(16, 8), g(24, 8)]
}
struct Table { next: usize, done: Vec<Option<(usize, Answer)>>, again: Vec<bool>, did: [usize; 3], checked: [usize; 3], ready: Option<f64> }

fn main() {
    // A worker that fails ends the whole job: otherwise the others would wait for it.
    let said = std::panic::take_hook(); std::panic::set_hook(Box::new(move |why| { said(why); std::process::exit(1) }));
    let mut a: Vec<String> = std::env::args().collect(); a[1] = std::fs::canonicalize(&a[1]).expect("program").to_string_lossy().into_owned(); let n: Vec<u64> = a[3..7].iter().map(|s| s.parse().unwrap()).collect();
    let (first, step, count, block) = (n[0], n[1], n[2], n[3]); let blocks = count.div_ceil(block) as usize;
    let who = a.get(7).cloned().unwrap_or("pkb".into()); let names = ["processor", "card", "board"];
    let ask = |i: usize| -> Ask { let from = i as u64 * block; (((first + from * step) % (1 << 32)) as u32, step as u32, block.min(count - from) as u32) };
    let table = Mutex::new(Table { next: 0, done: vec![None; blocks], again: vec![false; blocks], did: [0; 3], checked: [0; 3], ready: None });
    let begun = Instant::now();
    std::thread::scope(|s| for w in 0..3 {
        if !who.contains(["p", "k", "b"][w]) { continue; }
        let (table, ask, a) = (&table, &ask, &a);
        s.spawn(move || {
            let mut port = if w == 2 { Some(open(&a[2])) } else { None };
            let mut work = |i: usize| match w { 0 => program(&a[1], "0", ask(i)), 1 => program(&a[1], "1", ask(i)), _ => board(port.as_mut().unwrap(), ask(i)) };
            loop {
                let i = { let mut t = table.lock().unwrap(); if t.next == blocks { break; } t.next += 1; t.next - 1 };
                let y = work(i); let mut t = table.lock().unwrap(); t.done[i] = Some((w, y)); t.did[w] += 1;
                if t.done.iter().all(|d| d.is_some()) { t.ready = Some(begun.elapsed().as_secs_f64()); }
            }
            // One check each, of another's work.
            loop {
                let (i, by, want) = { let mut t = table.lock().unwrap();
                    let found = (0..blocks).find(|&i| !t.again[i] && matches!(t.done[i], Some((by, _)) if by != w));
                    match found { Some(i) => { t.again[i] = true; let d = t.done[i].unwrap(); (i, d.0, d.1) } None if t.next == blocks && t.done.iter().any(|d| d.is_none()) => { drop(t); std::thread::sleep(Duration::from_millis(20)); continue; } None => break } };
                let y = work(i); assert!(y == want, "block {i}: {} says {y:?}, {} {want:?}", names[w], names[by]); table.lock().unwrap().checked[w] += 1; break;
            }
        });
    });
    let t = table.into_inner().unwrap(); let mut all = [0u64; 3]; for d in &t.done { let y = d.unwrap().1; all[0] += y[0]; all[1] = (all[1] + y[1]) % (1 << 32); all[2] += y[2]; }
    let took = t.ready.unwrap();
    for w in 0..3 { if t.did[w] + t.checked[w] > 0 { println!("{}: {} blocks, {} of another's checked and the same", names[w], t.did[w], t.checked[w]); } }
    println!("{count} answers in {took:.2} s, {:.1} million a second; sums {all:?}", count as f64 / took / 1e6);
}
