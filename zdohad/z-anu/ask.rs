// Asks the board and says whether it is right.   ask COM5 START STEP COUNT WHAT     WHAT: work or dark, the same function here
use std::ffi::c_void; use std::io::{Read, Write}; use std::os::windows::io::AsRawHandle; use std::time::{Duration, Instant};
#[link(name = "kernel32")] extern "system" { fn BuildCommDCBA(text: *const u8, dcb: *mut u32) -> i32; fn SetCommState(h: *mut c_void, dcb: *const u32) -> i32; fn SetCommTimeouts(h: *mut c_void, t: *const u32) -> i32; fn PurgeComm(h: *mut c_void, what: u32) -> i32; }
fn work(s: u32) -> Option<u32> { let mut t = 0; for k in 0..8u32 { let mut n = s.checked_add(k)?; while n != 1 { n = if n % 2 == 0 { n / 2 } else { n.checked_mul(3)?.checked_add(1)? }; t += 1; } } Some(t) }
fn dark(x: u32) -> Option<u32> { let (d, q) = (x % 256, x / 256); if q < 3 { return Some(if d > 6 { d * 2000 / 3 } else { 0 }); } if d * 135 > q.checked_mul(400)? { Some(d * 1350 / q) } else { q.checked_mul(131072)?; Some(0) } }
fn main() {
    let a: Vec<String> = std::env::args().collect(); let n: Vec<u32> = a[2..5].iter().map(|s| s.parse().unwrap()).collect();
    let f: fn(u32) -> Option<u32> = if a[5] == "work" { work } else { dark };
    let t = Instant::now(); let (mut sum, mut mix, mut bad) = (0u64, 0u32, 0u32);
    for k in 0..n[2] { match f(n[0].wrapping_add(k.wrapping_mul(n[1]))) { Some(y) => { sum += y as u64; mix = mix.wrapping_add(y.wrapping_mul(2u32.wrapping_mul(k).wrapping_add(1))); } None => bad += 1 } }
    let here = t.elapsed().as_secs_f64(); println!("computer {sum} {mix} bad {bad}, {here:.3} s on one core");
    if a[1] == "-" { println!("{sum:016X}{mix:08X}{bad:08X}"); return; }
    let mut port = std::fs::OpenOptions::new().read(true).write(true).open(format!(r"\\.\{}", a[1])).unwrap(); let h = port.as_raw_handle() as *mut c_void;
    let mut dcb = [0u32; 7]; dcb[0] = 28; let to = [20u32, 0, 20, 0, 0];
    unsafe { assert!(BuildCommDCBA(b"baud=3000000 parity=N data=8 stop=1\0".as_ptr(), dcb.as_mut_ptr()) != 0 && SetCommState(h, dcb.as_ptr()) != 0 && SetCommTimeouts(h, to.as_ptr()) != 0); PurgeComm(h, 15); }
    let o: Vec<u8> = n.iter().flat_map(|x| x.to_le_bytes()).collect(); port.write_all(&o).unwrap();
    let (t, mut l, mut b) = (Instant::now(), vec![], [0u8; 1]);
    while t.elapsed() < Duration::from_secs(60) && l.last() != Some(&10) { if port.read(&mut b).unwrap() == 1 { l.push(b[0]); } }
    if l.len() != 49 { println!("board silent or garbled: {}", String::from_utf8_lossy(&l)); std::process::exit(1); }
    let g = |i: usize, m: usize| u64::from_str_radix(std::str::from_utf8(&l[i..i + m]).unwrap(), 16).unwrap();
    let c = g(32, 16); println!("board    {} {} bad {}, {:.6} s, {:.0} a second", g(0, 16), g(16, 8), g(24, 8), c as f64 / 5e7, n[2] as f64 * 5e7 / c as f64);
    let same = g(0, 16) == sum && g(16, 8) == mix as u64 && g(24, 8) == bad as u64; println!("{}", if same { "the same" } else { "DIFFERENT" }); if !same { std::process::exit(1); }
}
