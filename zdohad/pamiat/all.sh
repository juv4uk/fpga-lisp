sh sim.sh sound "" &
sh sim.sh none "-Ptb.M0=1 -Ptb.M1=1" &
sh sim.sh one-chip "-Ptb.M1=1" &
wait
sh sim.sh stuck-bit-4 "-Ptb.S1=1" &
sh sim.sh half-size "-Ptb.A0=1" &
wait
