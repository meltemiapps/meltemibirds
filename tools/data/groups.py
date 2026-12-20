# SPDX-License-Identifier: GPL-3.0-or-later
"""Friendly group and typical habitat of every bird family. The habitat is a simplification for the app's themes."""
ORDERS = {"Struthioniformes":"flightless","Rheiformes":"flightless","Apterygiformes":"flightless","Casuariiformes":"flightless","Tinamiformes":"flightless","Anseriformes":"waterfowl","Galliformes":"gamebirds",
 "Caprimulgiformes":"nightjars","Steatornithiformes":"nightjars","Nyctibiiformes":"nightjars","Podargiformes":"nightjars","Aegotheliformes":"nightjars","Apodiformes":"swifts","Musophagiformes":"cuckoos","Cuculiformes":"cuckoos",
 "Otidiformes":"cranes","Mesitornithiformes":"cranes","Gruiformes":"cranes","Pterocliformes":"pigeons","Columbiformes":"pigeons","Podicipediformes":"divers","Gaviiformes":"divers","Phoenicopteriformes":"herons","Ciconiiformes":"herons","Pelecaniformes":"herons",
 "Charadriiformes":"waders","Eurypygiformes":"cranes","Phaethontiformes":"seabirds","Sphenisciformes":"penguins","Procellariiformes":"seabirds","Suliformes":"seabirds","Opisthocomiformes":"cuckoos","Accipitriformes":"raptors","Cathartiformes":"raptors","Falconiformes":"raptors","Cariamiformes":"cranes",
 "Strigiformes":"owls","Coliiformes":"cuckoos","Leptosomiformes":"kingfishers","Trogoniformes":"kingfishers","Bucerotiformes":"kingfishers","Coraciiformes":"kingfishers","Piciformes":"woodpeckers","Psittaciformes":"parrots"}
FAMILIES = {"Laridae":"gulls","Stercorariidae":"seabirds","Alcidae":"seabirds"}
def _f(g, s): FAMILIES.update({x: g for x in s.split()})
_f("crows","Laniidae Corvidae Oriolidae Paradisaeidae Corcoracidae Dicruridae Artamidae Ptilonorhynchidae Malaconotidae")
_f("larks","Alaudidae Hirundinidae Eremomelidae")
_f("warblers","Paridae Remizidae Panuridae Cettiidae Scotocercidae Aegithalidae Phylloscopidae Acrocephalidae Locustellidae Cisticolidae Sylviidae Paradoxornithidae Regulidae Parulidae Macrosphenidae Polioptilidae")
_f("thrushes","Turdidae Muscicapidae Cinclidae Sturnidae Mimidae Troglodytidae Sittidae Tichodromidae Certhiidae Bombycillidae")
_f("finches","Passeridae Prunellidae Motacillidae Fringillidae Calcariidae Emberizidae Passerellidae Estrildidae Ploceidae Viduidae Icteridae Cardinalidae")
H = {}
def _h(h, s): H.update({x: h for x in s.split()})
_h("sea","Phaethontidae Oceanitidae Diomedeidae Hydrobatidae Procellariidae Fregatidae Sulidae Stercorariidae Alcidae")
_h("coast","Laridae Haematopodidae Dromadidae Phalacrocoracidae Pluvianellidae Gaviidae Pandionidae"); _h("ice","Spheniscidae Chionidae")
_h("wetland","Anhimidae Anseranatidae Anatidae Heliornithidae Rallidae Gruidae Aramidae Podicipedidae Phoenicopteridae Ibidorhynchidae Recurvirostridae Charadriidae Pluvianidae Rostratulidae Jacanidae Scolopacidae Eurypygidae Ciconiidae Anhingidae Threskiornithidae Ardeidae Scopidae Balaenicipitidae Pelecanidae Opisthocomidae Alcedinidae Remizidae Panuridae Acrocephalidae Locustellidae Donacobiidae Cinclidae")
_h("grassland","Struthionidae Rheidae Numididae Phasianidae Otididae Turnicidae Pedionomidae Cariamidae Sagittariidae Glareolidae Burhinidae Upupidae Coraciidae Meropidae Alaudidae Motacillidae Cisticolidae Estrildidae Ploceidae Viduidae Passerellidae Buphagidae Icteridae Falconidae Calcariidae")
_h("desert","Pteroclidae Scotocercidae Hypocoliidae"); _h("mountain","Cathartidae Accipitridae Thinocoridae Tichodromidae Prunellidae"); _h("town","Hirundinidae Passeridae Sturnidae Apodidae")
_h("maquis","Sylviidae Laniidae Odontophoridae Emberizidae Coliidae Maluridae Macrosphenidae Muscicapidae Mimidae Odontophoridae")
def group(order, family): return FAMILIES.get(family) or ORDERS.get(order, "tropical")
def habitat(family): return H.get(family, "forest")
