# Room tests

Each room can have its own test here, `<room>.gd`. `tests/test_house.gd` runs every one, in name order, after its own tests, in the real house with fake hands.

A room test is a script with one function, `run(t)`. `t` is the house test, so you can use what it uses:

- `t.check("what should be true", ok)` counts a failure when `ok` is false.
- `t._holdable("moving oven door")` and `t._behaviour("toaster")` find a part's holdable and a prop's behaviour.
- `t._go(t.left, point)` moves a hand there, `t._grip(t.left, true)` squeezes it, `t._frames(30)` waits; `await` each one.
- `t.app` is the app (`t.app.house`, `t.app.grabber`), and `t.left`, `t.right` are the two hands.

Afterwards the house test lets go of everything, brings the hands back and tidies the house. `kitchen.gd` is a short example.
