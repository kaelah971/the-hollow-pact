class_name Layers
## Physics layer bits shared by every area.
const WORLD := 1      # terrain, trunks, walls, posts, altar: blocks everyone and sight
const PLAYER := 2
const MONSTER := 4
const LOW := 8        # logs, rubble: the player must jump them; monsters clamber over; blocks sight when crouched
const SIGHT := WORLD | LOW
