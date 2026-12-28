function love.conf(t)
  t.identity = "qaranta"
  t.window.title = "QARANTA (Lua / LOVE)"
  t.window.width = 520
  t.window.height = 600
  t.window.resizable = true
  t.window.minwidth = 320
  t.window.minheight = 380
  t.modules.audio = false
  t.modules.sound = false
  t.modules.physics = false
  t.modules.joystick = false
end
