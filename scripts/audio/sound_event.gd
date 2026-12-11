class_name SoundEvent
extends Resource
## Un sonido del juego ("hit", "dodge"…): uno o varios archivos entre los que se
## elige al azar, con variación de tono para que no suene siempre igual.
## Se definen en resources/audio/sound_bank.tres (SoundBank).

@export var id: StringName
@export var streams: Array[AudioStream] = []
@export_range(-30.0, 12.0) var volume_db: float = 0.0
## Tono base: < 1 más grave y lento (mandoble), > 1 más agudo y rápido (dagas).
@export_range(0.3, 3.0) var pitch: float = 1.0
## El tono se elige entre pitch × (1 ± pitch_jitter).
@export_range(0.0, 0.5) var pitch_jitter: float = 0.06
## Variación de volumen (dB, ±): con la de tono evita que los golpes cansen.
@export_range(0.0, 6.0) var volume_jitter: float = 0.0
## Al sonar, baja de golpe los eventos que empiezan por este prefijo y siguen
## sonando (los impactos atenúan la cola del tajo: "swing" → swing, swing_dagger…).
@export var duck_prefix: StringName = &""
@export_range(-40.0, 0.0) var duck_db: float = -12.0
## Separación mínima entre dos reproducciones (s): evita el ruido de 10 golpes a la vez.
@export var min_interval: float = 0.04
## Cuántas copias pueden sonar a la vez como máximo.
@export var max_voices: int = 3
## Música: se repite y sale por el bus Music en lugar de SFX.
@export var is_music: bool = false
