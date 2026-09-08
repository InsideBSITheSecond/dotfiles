hl.config({
  general = {
    gaps_in = 5,
    gaps_out = 10,

    border_size = 1,

    ["col.active_border"] = { colors = { "rgba(33ccffee)", "rgba(00ff99ee)" }, angle = 45 },

    --col.active_border = rgba(33ccffee) rgba(00ff99ee) 45deg
    ["col.inactive_border"] = "rgba(595959aa)",

    allow_tearing = false,

    layout = "dwindle"
  }
})