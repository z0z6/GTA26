## Balans rozgrywki: dług, kary i pistolet. Jedno miejsce do strojenia (jak scale_cfg.gd dla skali).

# ---------------------------------------------------------------- dług (presja)
const DEBT_START := 12480.0
const DEBT_MAX := 40000.0           # limit, po którym komornik zajmuje wszystko (dawniej 25 000 zł)
const INTEREST_PER_MIN := 0.012     # odsetki: 1,2% na minutę (dawniej 3,2%)
const FINE_MULT := 0.6              # mnożnik kar za złapanie przez wierzyciela (windykator 1200 → 720 zł)
const COIN_VALUE := 300.0           # moneta spłaca tyle długu (dawniej 200 zł)
const CAR_FINE := 200.0             # mandat za wpadnięcie pod auto (dawniej 300 zł)
const NPC_THROW_FINE := 200.0       # rzut w przechodnia (dawniej 300 zł)
const OWN_BLAST_FINE := 200.0       # własna petarda (dawniej 300 zł)

# ---------------------------------------------------------------- pistolet
const GUN_NAME := "Pistolet"
const GUN_START_AMMO := 12          # naboje na start
const GUN_BAG_AMMO := 6             # naboje z każdej torby
const GUN_RANGE := 9.0              # zasięg w kaflach (ok. 39 m, prawie cały ekran)
const GUN_COOLDOWN := 0.3           # s między strzałami
const GUN_STUN := 3.5               # s ogłuszenia trafionego wierzyciela (kamień: 0,9 s)
const GUN_PUSH := 1.0               # odrzut trafionego (kafle)
## ile trafień, zanim wierzyciel ucieknie z okolicy (wraca później z innej strony)
const GUN_HITS := {"wind": 2, "chw": 2, "kon": 2, "kom": 3}
const GUN_DROP_COINS := 2           # monety, które gubi uciekający wierzyciel
const GUN_NPC_FINE := 1500.0        # strzał w przechodnia: wysoka kara
const GUN_NOISE_R := 10.0           # w tym promieniu przechodnie panikują po strzale


## Kara za złapanie, zaokrąglona do 10 zł.
static func touch_fine(base: int) -> float:
	return roundf(base * FINE_MULT / 10.0) * 10.0
