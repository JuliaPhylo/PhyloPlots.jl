```@setup untangling
using PhyloNetworks, PhyloPlots, RCall, DataFrames
mkpath("../assets/figures")
figname(x) = joinpath("..", "assets", "figures", x)
# name2color = Dict(( v => v in ("Ket","Koryak","Saqqaq") ? "red4" :
# (v in ("Yoruba","Malta","Han") ? "black" : "red2")) for v in tiplabels(net))
```

# Untangling edges

The network we use now is more complex. It comes from
[Moreno-Mayar et al. (2018)](https://doi.org/10.1038/nature25173),
It is the admixture graph shown in their Fig.3, estimated using
genome-wide data from contemporary and ancient humans,
to understand the history of arctic populations.
Its edge lengths are in `drift' units ×1000. For example, a length of 40
is approximately 0.04 coalescent units (generations/(2Nₑ)).

```@example untangling
net = readnewick("(Yoruba:172,(
 (#H1:6::0.49,(#H2:1::0.21,((Malta:420,#H3:2::0.26):0,#H4:21::0.40):0):32)ANE:41,
 ((
   ((USR1:50,
    ((#H6:3::0.33,(Athabascan:9)#H5:7::0.88)North_Nat._Am.:18,
     (Anzick:18,Aymara:42)South_Nat._Am.:12):26
   )Ancestral_Nat._Am.:0)#H4:49::0.60,
   ((((Koryak:12)#H2:7::0.79,#H5:0::0.12):34,
     ((Saqqaq:110,(Greenlander:27)#H6:12::0.67):0)#H3:17::0.74):15,
     (Ket:25)#H1:6::0.51):3):40,Han:2)East_Asia:60
):0);" );
nothing # hide
```

We plot this network in 4 different ways below. Neither can avoid crossing
edges, because in fact there is no way to completely avoid them.
We show node numbers to help match nodes across different drawings.

```@example untangling
R"svg"(figname("untangling1.svg"), width=7, height=7) # hide
R"layout"([1 2; 3 4]); R"par"(mar=[0,0,.8,0]) # hide
plot(net, shownodenumber=true, xlim=[0,13]);
R"mtext"("style=:majortree", side=3, line=-1); # hide
plot(net, shownodenumber=true, xlim=[0,13], style=:lsatree);
R"mtext"("style=:lsatree", side=3, line=-1); # hide
plot(net, shownodenumber=true, xlim=[0,13], minimizeRD=0);
plot(net, shownodenumber=true, xlim=[0,13], minimizeRD=0, style=:lsatree);
R"mtext"("minimizeRD=0", side=3, line=-3, adj=-.1); # hide
R"dev.off()" # hide
nothing # hide
```
![arctic_initial](../assets/figures/untangling1.svg)

- For complex networks like this one, the `:majortree` and `:lsatree` styles
  can differ substantially (left vs. right).
- top right: minimizing the reticulate displacement (RD)
  on the `:lsatree` style places the Malta population near the middle
  because its lineage is the source of many admixture events.
  But this causes many hybrid (or admixture) edges to overlap,
  and poor visualization.
- bottom right: turning off the attempt to minimize the RD
  makes the admixture events visible.

Top right: let's say that we like this one best so far,
except that we would prefer to place the Malta population near the bottom
with the Yoruba and Han populations, because these 3 populations are
outgroups to all the others, which are from Siberia or the Americas.

To control the placement of edges, we can use `minimizeRD=0` and
"rotate" sister edges around their parent node.
Here, this means starting from the plot in the bottom left,
and rotating the edges children of node 22. The next steps are,
for example, to rotate the children edges of nodes -9 and 16,
to bring closer the parents of some admixture events at the cost
of making others (involving the outgroups) farther away.
And then around node -16 to bring the Ket population down closer
to the Karyak population, which is geographically closer.

```@example untangling
R"svg"(figname("untangling2.svg"), width=10.5, height=3.5) # hide
R"layout"([1 2 3]); R"par"(mar=[0,0,.5,0]); # hide
rotate!(net, 22)
plot(net, shownodenumber=true, xlim=[0,12], minimizeRD=0, edgecolor="grey");
R"mtext"("after rotating edges at node 22", side=3, line=-1.2); # hide
rotate!(net, -9); rotate!(net, 16)
plot(net, shownodenumber=true, xlim=[0,12], minimizeRD=0, edgecolor="grey");
R"mtext"("then at nodes -9 & 16", side=3, line=-1.2); # hide
rotate!(net, -16)
plot(net, shownodenumber=true, xlim=[0,12], minimizeRD=0, edgecolor="grey");
R"mtext"("and then at node -16", side=3, line=-1.2); # hide
R"dev.off()" # hide
nothing # hide
```
![arctic_rotate](../assets/figures/untangling2.svg)


We can then try other options, such as `curved=:none` to get straight hybrid edges.
In the third plot (right), each horizontal segment has the length of its edge.
For minor edges, the extra curved segment simply connects to the
admixted population, so it can go forward or backwards instead of vertically
where the network is not time-consistent. Here, with edge lengths in drift units,
the network is very far from being time-consistent!

```@example untangling
R"svg"(figname("untangling3.svg"), width=10.5, height=3.5) # hide
R"layout"([1 2 3]); R"par"(mar=[0,0,.5,0]); # hide
plot(net, minimizeRD=0, curved=:none, xlim=[0,12]);
R"mtext"("curved=:none", side=3, line=-1.2); # hide
rotate!(net, 7); rotate!(net, -5)
plot(net, minimizeRD=0, style=:fulltree, xlim=[0,12]);
R"mtext"("fulltree style", side=3, line=-1.2); # hide
plot(net, minimizeRD=0, style=:fulltree, useedgelength=true, showedgelength=true);
R"mtext"("fulltree, use & show edge lengths", side=3, line=-1.2); # hide
R"dev.off()" # hide
nothing # hide
```
![arctic_edgelengths](../assets/figures/untangling3.svg)


!!! note "in short:"
    - For fine control, combine the option `minimizeRD=0` with
      `rotate!` to modify the order (left/right or top/down) of sister edges.
    - The `:fulltree` style with `useedgelength=true` is useful
      to see if a network is time-consistent --or not!
