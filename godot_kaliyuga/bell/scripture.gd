extends RefCounted

# Shot, speaker, text, hold in seconds, action. The bell's missing fourth stroke
# recurs in the ferry manifest, the deflection rhythm and the final exchange.
const SCENES={
"arrival":[
["vista","","T H E   L A S T   B E L L",5.4,"bell"],
["water","SAVITRI","When the water reached the steps, the watch rang the bell three times.",5.2,"bell"],
["shoulder","RUDRA","I heard four.",3.2,"bell"],
["face","SAVITRI","So did I. That last one came from under the river.",5.3,"cast"],
["reverse","RUDRA","Who’s keeping watch in a dead city?",4.3,"turn"],
["wide","SAVITRI","Someone who still thinks we can get them out.",4.5,"wake"]],
"promise":[
["two","RUDRA","You knew the names of those men.",3.7,"turn"],
["face","SAVITRI","I ferried their children across. Seven boats. Every oar wrapped in cloth.",5.8,"look"],
["shoulder","RUDRA","Why muffle the oars?",3.2,""],
["face","SAVITRI","Their captain had orders to seal the river gate. His little girl was on my last boat.",6.4,"cast"],
["reverse","RUDRA","Vrikodara. They said he burned his own watch.",4.5,""],
["face","SAVITRI","He did. The Listener found him counting the empty beds.",5.3,"look"],
["two","SAVITRI","It only needed to ask him one question.",4.1,""],
["water","THE LISTENER","What kind of father stops looking?",4.2,"dark"],
["face","SAVITRI","Take my flame. When his blood moves, burn it before it learns his shape.",6.,"gift"]],
"furnace":[
["vista","","II    /    THE COURT OF ASH",4.5,""],
["shoulder","SAVITRI","They melted down the bells to cast these chains.",4.3,""],
["wide","RUDRA","Then let’s give them their voices back.",4.,"wake"]],
"records":[
["vista","","III    /    THE NAMES OF THE LIVING",4.6,"bell"],
["two","SAVITRI","The names were cut into three stones. Touch them in the order the boats left.",5.6,"cast"],
["reverse","RUDRA","Why is the last stone turned to the wall?",4.2,""],
["face","SAVITRI","I turned it.",3.6,"look"]],
"manifest0":[
["relic","RUDRA","Forty children. No soldiers. Who took the oars?",4.5,""],
["face","SAVITRI","The women who made the ropes. One of them taught me to swim.",5.7,"look"],
["shoulder","THE LISTENER","Ask her who cut the ropes behind them.",4.3,"dark"]],
"manifest1":[
["relic","SAVITRI","Boat four. One girl refused to give her name.",4.6,""],
["reverse","RUDRA","She knew names could be used to find her.",4.2,""],
["face","SAVITRI","She wanted to be the one who chose when to come home.",5.5,""]],
"manifest2":[
["relic","RUDRA","Boat seven. Mira, daughter of the watch. Arrived alive.",5.1,"bell"],
["face","SAVITRI","Look at the wet stone. That shadow is his.",4.2,"look"],
["wide","THE LISTENER","If he forgives you, who will punish you?",4.3,"dark"]],
"proof":[
["water","RUDRA","A child’s handprint. Someone went over it with a chisel.",5.2,""],
["face","SAVITRI","She insisted on signing for herself. She was six.",5.3,"look"],
["reverse","RUDRA","You told him his daughter died.",4.1,""],
["face","SAVITRI","I told no one where the children went. There were soldiers on both banks.",6.4,""],
["two","RUDRA","And now?",2.8,"turn"],
["face","SAVITRI","Now I need you to keep him alive long enough to hear me.",5.3,"cast"]],
"wrath":[
["vista","","IV    /    THE DROWNED WATCH",4.3,"bell"],
["low","VRIKODARA","Ferryman! You’re seven years late.",4.6,"roar"],
["shoulder","RUDRA","Your daughter crossed the river.",4.1,""],
["boss","VRIKODARA","I walked that bank until the bones came through my feet.",5.4,""],
["low","VRIKODARA","Every night I heard her knock. Three times against the hull.",5.2,"heavy"],
["reverse","RUDRA","Who taught you to listen for a fourth?",4.,""],
["wide","VRIKODARA","Cut me open. See how many fathers you’ll have to kill.",5.1,"roar"]],
"red":[
["low","VRIKODARA","I gave you my hands. I gave you my watch. Where is she?",5.7,"roar"],
["boss","THE LISTENER","He knows. Make him tell you.",4.,"dark"],
["shoulder","SAVITRI","The floor is answering him. Get clear of those cracks!",4.7,"wake"]],
"mercy":[
["wide","","",2.2,"silence"],
["boss","VRIKODARA","I can’t hear her.",4.,"kneel"],
["face","SAVITRI","I brought you something.",3.7,"cast"],
["water","","",3.6,"knock"],
["boss","VRIKODARA","Three quick. One slow. She used to knock like that when I came home.",6.2,""],
["face","SAVITRI","She’s thirteen now. She builds boats.",5.1,"look"],
["boss","VRIKODARA","Does she know what I did?",4.,""],
["reverse","RUDRA","Tell her yourself.",3.8,"turn"],
["two","SAVITRI","The tide turns at dawn. I’ll keep a seat.",4.5,""],
["water","THE LISTENER","Rudra. Would you like to hear your mother’s voice?",5.,"dark"],
["reverse","RUDRA","Savitri… how does it know her song?",4.5,""],
["face","SAVITRI","Don’t finish the tune.",4.2,"look"],
["vista","","",4.,"bell"]]}

