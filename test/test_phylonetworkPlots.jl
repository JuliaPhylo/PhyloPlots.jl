@testset "correct coordinates" begin

@testset "basic, edgenode_coordinate" begin
  net = readnewick("(A:2.5,((B:1,#H1:0.5::0.1):1,(C:1,(D:0.5)#H1:0.5::0.9):1):0.5);")
  # in this order:
  # edge_xB, edge_xE, edge_yB, edge_yE,
  # node_x, node_y, node_yB, node_yE,
  # minoredge_xB, minoredge_xE, minoredge_yB, minoredge_yE,
  # xmin, xmax, ymin, ymax, rdisplacement
  @test PhyloPlots.edgenode_coordinates(net, true, :fulltree, false, 0) == (
    [0.0, 1.5, 1.5, 0.5, 1.5, 2.0, 1.5, 0.5, 0.0],
    [2.5, 2.5, 2.0, 1.5, 2.5, 2.5, 2.0, 1.5, 0.5],
    [1.0, 2.0, 3.0, 2.5, 4.0, 5.0, 5.0, 4.5, 3.5],
    [1.0, 2.0, 3.0, 2.5, 4.0, 5.0, 5.0, 4.5, 3.5],
    [2.5, 2.5, 1.5, 2.5, 2.5, 2.0, 1.5, 0.5, 0.0],
    [1.0, 2.0, 2.5, 4.0, 5.0, 5.0, 4.5, 3.5, 3.0],
    [1.0, 2.0, 2.0, 4.0, 5.0, 5.0, 4.0, 2.5, 1.0],
    [1.0, 2.0, 3.0, 4.0, 5.0, 5.0, 5.0, 4.5, 3.5],
    [2.0], [2.0], [3.0], [5.0], 0.0, 2.5, 1.0, 5.0, 2.0)
  @test PhyloPlots.edgenode_coordinates(net, true, :majortree, false, 0, false) == (
    [0.0, 1.5, 1.5, 0.5, 1.5, 2.0, 1.5, 0.5, 0.0],
    [2.5, 2.5, 1.5, 1.5, 2.5, 2.5, 2.0, 1.5, 0.5],
    [1.0, 2.0, 2.0, 2.0, 3.0, 4.0, 4.0, 3.5, 3.0],
    [1.0, 2.0, 2.0, 2.0, 3.0, 4.0, 4.0, 3.5, 3.0],
    [2.5, 2.5, 1.5, 2.5, 2.5, 2.0, 1.5, 0.5, 0.0],
    [1.0, 2.0, 2.0, 3.0, 4.0, 4.0, 3.5, 3.0, 2.5],
    [1.0, 2.0, 2.0, 3.0, 4.0, 4.0, 3.0, 2.0, 1.0],
    [1.0, 2.0, 2.0, 3.0, 4.0, 4.0, 4.0, 3.5, 3.0],
    [1.5], [2.0], [2.0], [4.0], 0.0, 2.5, 1.0, 4, 2.0)
  @test PhyloPlots.edgenode_coordinates(net, false, :majortree, false, 0, false) == (
    [0.0, 2.0, 2.0, 1.0, 2.0, 3.0, 2.0, 1.0, 0.0],
    [4.0, 4.0, 2.0, 2.0, 4.0, 4.0, 3.0, 2.0, 1.0],
    [1.0, 2.0, 2.0, 2.0, 3.0, 4.0, 4.0, 3.5, 3.0],
    [1.0, 2.0, 2.0, 2.0, 3.0, 4.0, 4.0, 3.5, 3.0],
    [4.0, 4.0, 2.0, 4.0, 4.0, 3.0, 2.0, 1.0, 0.0],
    [1.0, 2.0, 2.0, 3.0, 4.0, 4.0, 3.5, 3.0, 2.5],
    [1.0, 2.0, 2.0, 3.0, 4.0, 4.0, 3.0, 2.0, 1.0],
    [1.0, 2.0, 2.0, 3.0, 4.0, 4.0, 4.0, 3.5, 3.0],
    [2.0], [3.0], [2.0], [4.0], 0.0, 4.0, 1.0, 4, 2.0)
  dat = DataFrame(node=[-5,-3,-4,5,100],bs=["90","95","99","mytip","bogus"],edge=[8,9,4,6,200]);
  @test_logs (:warn, "Some node numbers in the nodelabel data frame are not found in the network:\n 100") PhyloPlots.check_nodedataframe(net, dat);
  @test_logs (:warn, "nodelabel should have 2+ columns, the first one giving the node numbers (Integer)") PhyloPlots.check_nodedataframe(net, dat[!,2:3])
  dat = DataFrame(node=[-5,-3,missing,5],
                  bs=["90","95","99","mytip"],edge=[8,9,4,6]);
  @test PhyloPlots.check_nodedataframe(net, dat) == (true,
    DataFrame(node=[-5,-3,5],bs=["90","95","mytip"],edge=[8,9,6]))
  dat = DataFrame(node=[-5,-3,-4,5],bs=["90","95","99","mytips"]);
  @test PhyloPlots.prepare_nodedataframe(net,dat,true,true,true,collect(1.:9),collect(10.:18)) ==
    DataFrame(name=["A","B","","C","D","H1","","",""],
    num=["1","2","-4","4","5","3","-5","-3","-2"],
    lab=["","","99","","mytips","","90","95",""],
    lea=[true,true,false,true,true,false,false,false,false],
    x=collect(1.:9), y=collect(10.:18))
  dat = DataFrame(edge=[8,9,4,6,200],bs=["90","95","99","mytips","bogus"]);
  @test_logs (:warn, "Some edge numbers in the edgelabel data frame are not found in the network:\n 200") PhyloPlots.prepare_edgedataframe(
    net,dat,:fulltree,collect(1.:9),collect(10.:18),collect(19.:27),collect(28.:36),
    [6.5],[8.5],[24.5],[26.5], :minor, 0.3);
  dat = DataFrame(edge=[8,9,4,6],bs=[missing,"95","99","mytips"]);
  @test PhyloPlots.prepare_edgedataframe(net,dat,:majortree,collect(1.:9),collect(11.:19),
    collect(21.:29),collect(31.:39),[7.],[9.],[27.],[29.],:none,0.3) == (true, DataFrame(
    len=["2.5","1","0.5","1","1","0.5","0.5","1","0.5"],
    gam=["1","1","0.1","1","1","1","0.9","1","1"],
    num=["1","2","3","4","5","6","7","8","9"],
    lab=["","","","99","","mytips","","","95"], # if not missing: "90" second to last (row 8)
    hyb=[false,false,true,false,false,false,true,false,false],
    min=[false,false,true,false,false,false,false,false,false],
    x=collect(6.:14),y=collect(26.:34)))

  # example with level-2 network, non-tree child:
  # one hybrid node ends up as a leaf in the major tree.
  # no major child edge to follow to set coordinates
  net = readnewick("((((B)#H1:::0.2)#H2,((D,C,#H2:::0.8)S1,(#H1,A)S2)S3)S4);")
  @test_logs plot(net, shownodenumber=true, showgamma=true, style=:fulltree, curved=:none);
  @test PhyloPlots.edgenode_coordinates(net, false, :fulltree, false, 0, false) == (
    [4.0, 3.0, 0.0, 2.0, 2.0, 2.0, 1.0, 3.0, 3.0, 1.0, 0.0],
    [5.0, 4.0, 3.0, 5.0, 5.0, 3.0, 2.0, 4.0, 5.0, 3.0, 1.0],
    [5.0, 4.0, 1.0, 2.0, 3.0, 4.0, 3.0, 5.0, 6.0, 5.5, 4.0],
    [5.0, 4.0, 1.0, 2.0, 3.0, 4.0, 3.0, 5.0, 6.0, 5.5, 4.0],
    [5.0, 4.0, 3.0, 5.0, 5.0, 2.0, 5.0, 3.0, 1.0, 0.0],
    [5.0, 5.0, 4.0, 2.0, 3.0, 3.0, 6.0, 5.5, 4.0, 3.5],
    [5.0, 5.0, 4.0, 2.0, 3.0, 2.0, 6.0, 5.0, 3.0, 1.0],
    [5.0, 5.0, 4.0, 2.0, 3.0, 4.0, 6.0, 6.0, 5.5, 4.0],
    [4.0, 3.0], [4.0, 3.0], [4.0, 1.0], [5.0, 4.0], 0.0, 5.0, 1.0, 6, 4.0)
  net = readnewick("((((B)#H1:::0.2)#H2,((D,C,#H2)S1,(#H1,A)S2)S3)S4);")
  @test_logs plot(net, shownodenumber=true, showgamma=true, style=:fulltree, curved=:none);
  @test PhyloPlots.edgenode_coordinates(net, false, :fulltree, false, 0, false) == (
    [4.0, 3.0, 0.0, 2.0, 2.0, 2.0, 1.0, 3.0, 3.0, 1.0, 0.0],
    [5.0, 4.0, 3.0, 5.0, 5.0, 3.0, 2.0, 4.0, 5.0, 3.0, 1.0],
    [5.0, 1.0, 1.0, 2.0, 3.0, 4.0, 3.0, 5.0, 6.0, 5.5, 4.0],
    [5.0, 1.0, 1.0, 2.0, 3.0, 4.0, 3.0, 5.0, 6.0, 5.5, 4.0],
    [5.0, 4.0, 3.0, 5.0, 5.0, 2.0, 5.0, 3.0, 1.0, 0.0],
    [5.0, 5.0, 1.0, 2.0, 3.0, 3.0, 6.0, 5.5, 4.0, 3.5],
    [5.0, 5.0, 1.0, 2.0, 3.0, 2.0, 6.0, 5.0, 3.0, 1.0],
    [5.0, 5.0, 1.0, 2.0, 3.0, 4.0, 6.0, 6.0, 5.5, 4.0],
    [4.0, 3.0], [4.0, 3.0], [1.0, 4.0], [5.0, 1.0], 0.0, 5.0, 1.0, 6, 7.0)
end # basic

@testset "node with nomajorchild" begin
  # limited testing for correctness
  net2 = readnewick("((((B)#H1)#H2,((D,C,#H2)S1,(#H1:::.8,A)S2)S3)S4);")
  ecd = Dict(1 => SubString("grey50"), 2 => 2, 3 => "violet") # color 2 = red in R
  res = (@test_logs plot(net2, style=:majortree, curved=:none, edgecolor=ecd,
    defaultedgecolor="turquoise"))
  @test keys(res) == (:xmin, :xmax, :ymin, :ymax, :node_x, :node_y,
    :node_y_lo, :node_y_hi, :edge_x_lo, :edge_x_hi, :edge_y_lo, :edge_y_hi,
    :arrow_x_lo, :arrow_x_hi, :arrow_y_lo, :arrow_y_hi,
    :node_data, :edge_data)
  @test res[:node_y_lo] == [4,4,1,2,3,2,5,4,2.5,1]
  @test res[:node_y_hi] == [4,4,1,2,3,3,5,5,4.5,3.5]
  @test res[:edge_x_lo] == [4,3,  0,  2,2,2,  1,  3,3,1,  0]
  @test res[:edge_x_hi] == [5,3,  3,  5,5,2,  2,  4,5,3,  1]
  @test res[:edge_y_lo] == [4,1,1,2,3,2.5,2.5,4,5,4.5,3.5]
  @test res[:edge_y_hi] == res[:edge_y_lo]
  @test res[:arrow_x_lo] == [3,2]
  @test res[:arrow_x_hi] == [4,3]
  @test res[:arrow_y_lo] == [1,2.5]
  @test res[:arrow_y_hi] == [4,1]
  @test res[:node_data].lab[[1,3]] == ["",""]
  @test res[:edge_data][[2,5],2:4] == DataFrame(
      gam=["0.2","1"], num=["2","5"], lab=["",""])
  res = (@test_logs plot(net2, style=:fulltree, curved=:none, preorder=false,
    edgelabel=DataFrame(num=[2,6], annotate=[85.0001,90]), minimizeRD=0))
  @test res[:node_y_lo] == [5,5,1,2,3,2,6,5,3,  1]
  @test res[:node_y_hi] == [5,5,1,2,3,4,6,6,5.5,4]
  @test res[:edge_x_lo] == [4,3,0,2,2,2,1,3,3,1,0]
  @test res[:edge_x_hi] == [5,4,3,5,5,3,2,4,5,3,1]
  @test res[:edge_y_lo] == [5,1,1,2,3,4,3,5,6,5.5,4]
  @test res[:edge_y_hi] == res[:edge_y_lo]
  @test res[:arrow_x_lo] == [4,3]
  @test res[:arrow_x_hi] == res[:arrow_x_lo] # bc :fulltree style
  @test res[:arrow_y_lo] == [1,4]
  @test res[:arrow_y_hi] == [5,1]
  @test res[:node_data].lab[[1,3]] == ["",""]
  @test res[:edge_data][[2,5],2:4] == DataFrame(
      gam=["0.2","1"], num=["2","5"], lab=["85",""])
  # bug at #35 (but not v2.1.0) with majortree: was missing 2 node labels & 1 edge length annotation
  net2 = readnewick("((((((f:0)i7:4)#H1:0::0.5)i8:12,e:4)i9:2)i17:0,((#H1:0::0.5)i11:0)i6:10)i10;")
  res = (@test_logs (:warn, r"^minimizeRD=9 > 8") plot(net2;
    shownodelabel=true, showedgelength=true, style=:majortree, minimizeRD=9))
  @test res[:node_data].x == [6,5,4,3,6,2  ,1  ,3,2,0]
  @test res[:node_data].y == [2,2,2,2,3,2.5,2.5,1,1,2]
  @test res[:edge_data].x == [5.5,4.5,3.5,2.5,4,1.5, .5,3.5, 2.5, 1]
  @test res[:edge_data].y ≈  [2,  2,  2,  2,  3,2.5,2.5,1.9142135623730951,1,1]
end # of nomajorchild

@testset "curved edges" begin
  # tree-child, level-2. not used for testing so far
  #net_lsa2 = readnewick("((((B)#H1:::0.6,C),((#H1:::0.4,D))#H2:::0.8),(#H2:::0.2,E));")

  # next net: overlapping segments when style=:majortree,
  #           and edge overlapping minor hybrid != major partner
  net = readnewick("((#H3:1.3,(A:3,((B:1.0)#H3:1,b1:2.0):0.5):1.5):0.3,D:3);")
  res = plot(net, curved=:both, style=:majortree,
    shownodenumber=true, showedgenumber=true)
  @test res[:node_data][!,4:6] == DataFrame(
    lea = Bool[1,1,0,1,0,0,0,1,0],
    x = [5,5,4,5,3,2,1,5,0.0],
    y = [1,2,2,3,2.5,2,2,4,2.5],
  )
  @test res[:edge_data][!,5:8] == DataFrame(
    hyb = Bool[1,0,0,1,0,0,0,0,0],
    min = Bool[1,0,0,0,0,0,0,0,0],
    x = [2.5,3.5,4.5,3.5,4,2.5,1.5,.5,2.5],
    y = [1.85,1,2,2.0428932188134525,3,2.5,2,2,4]
  )
  #
  # next net: not time-consistent, minor "corner" younger than youngest tip,
  # overlapping hybrid edges with style=:majortree (without curving edges)
  net = readnewick("((((b1:2,(B:1)#H3:1::0.3,b0:2):.5,#H3:1.3):.5,#H1:2):1,(((C:1)#H2:1::0.8)#H1:1::0.9,(((D:0.1)#H4:1::0.6,#H4:1.5):1,#H2:0.2):1):1);")
  #
  res = plot(net, curved=:both, style=:majortree, showedgelength=true)
  @test res[[:xmin,:xmax,:ymin,:ymax]] == (xmin=-.5, xmax=5.5, ymin=.5, ymax=5.5)
  @test res[[:node_y,:node_y_lo,:node_y_hi]] == (
    node_y    = [1,3,3,2,1.5,2,2,4,4,4,5,5,5,5,4.5,3],
    node_y_lo = [1,3,3,2,1,1.5,2,4,4,4,5,5,5,5,4.5,2],
    node_y_hi = [1,3,3,2,2,  2,2,4,4,4,5,5,5,5,5,4.5])
  @test res[[:edge_x_lo,:edge_x_hi, :edge_y_lo,:edge_y_hi]] == (
    edge_x_lo = [3,4,3,  3,2,  2,1,1,0,4,3,1,  4,3,3,2,2,1,0],
    edge_x_hi = [5,5,3,  5,3,  4,2,1,1,5,4,3,  5,4,3,3,2,2,1],
    edge_y_lo = [1,3,1.5,2,1.5,2,2,2,2,4,4,4.5,5,5,5,5,5,5,4.5],
    edge_y_hi = [1,3,1.5,2,1.5,3,2,2,2,4,4,4,  5,5,5,5,5,5,4.5]
  )
  @test res[[:arrow_x_lo, :arrow_x_hi, :arrow_y_lo, :arrow_y_hi]] == (
    arrow_x_lo = [3,  1,3,2],
    arrow_x_hi = [4,  3,4,4],
    arrow_y_lo = [1.5,2,5,5],
    arrow_y_hi = [3,  4,5,4]
  )
  @test res[:node_data] == DataFrame(
    name = ["b1","B","b0","C","D"],
    num = ["1","2","4","6","8"],
    lab = ["","","","",""],
    lea = [true,true,true,true,true],
    x = [5,5,5,5,5],
    y = [1,3,2,4,5],
  )
  @test res[:edge_data][!,[3,5,6,7]] == DataFrame(
    num = string.(1:19),
    hyb = Bool[0,0,1,0,0,1,0,1,0,0,1,1,0,1,1,0,1,0,0],
    min = Bool[0,0,1,0,0,0,0,1,0,0,0,0,0,0,1,0,1,0,0],
    x = [4,4.5,3.5,4,2.5,3,1.5,2,.5,4.5,3.5,2,4.5,3.5,3.5,2.5,3,1.5,.5],
  )
  @test res[:edge_data][!,:y] ≈
    [1,3,2.871320343559643,2,1.5,2.914213562373095,2,3.8284271247461903,2,4,4,4.042893218813453,5,5,4.85,5,4.085786437626905,5,4.5]
  #
  # same net, new options
  res = plot(net, curved=:minor, style=:majortree, showgamma=true,
    shownodenumber=true, preorder=false)
  @test res[:node_data] == DataFrame(
    name = ["b1","B","H3","b0","","","","C","H2","H1","D","H4","","","",""],
    num = string.([1,2,3,4,-5,-4,-3,6,7,5,8,9,-11,-10,-7,-2]),
    lab = repeat([""],16),
    lea = Bool[1,1,0,1,0,0,0,1,0,0,1,0,0,0,0,0],
    x = [5,5,4,5,3,2,1,5,4,3,5,4,3,2,1,0],
    y = [1,3,3,2,1.5,2,2,4,4,4,5,5,5,5,4.5,3],
  )
  @test res[:edge_data][!,5:7] == DataFrame(
    hyb = Bool[0,0,1,0,0,1,0,1,0,0,1,1,0,1,1,0,1,0,0],
    min = Bool[0,0,1,0,0,0,0,1,0,0,0,0,0,0,1,0,1,0,0],
    x = [4,4.5,3.5,4,2.5,3,1.5,2,.5,4.5,3.5,2,4.5,3.5,3.5,2.5,3,1.5,.5],
  )
  @test res[:edge_data][!,:y] ≈
    [1,3,2.871320343559643,2,1.5,3,2,3.8284271247461903,2,4,4,4,5,5,4.85,5,4.085786437626905,5,4.5]
  #
  res = plot(net, curved=:both, style=:fulltree, minimizeRD=0,
    shownodenumber=true, showedgenumber=true, preorder=false)
  @test res[:node_data][!,[:x,:y]] == DataFrame(
    x = [5,5,4,5,3,2,1,5,4,3,5,4,3,2,1,0],
    y = [1,4,4,3,2,2.5,3,6,6,6,7,7,7.5,8,7.5,5],
  )
  @test res[:edge_data][!,:x] ==
    [4,4.5,3.5,4,2.5,3,1.5,2,0.5,4.5,3.5,2,4.5,3.5,3.5,2.5,3,1.5,0.5]
  @test res[:edge_data][!,:y] ≈
    [1,4,2,3,2,3.871320343559643,2.5,5,3,6,6,6.128679656440358,7,7.042893218813453,8,7.5,9,8,7.5]
  #
  res = plot(net, curved=:minor, style=:fulltree, useedgelength=true,
    shownodenumber=true, showedgelength=true, minimizeRD=0, preorder=false)
  @test res[:node_data][!,[:x,:y]] == DataFrame(
    x = [4,3.8,2.8,4,2,1.5,1,4,3,2,4.1,4,3,2,1,0],
    y = [1,4,4,3,2,2.5,3,6,6,6,7,7,7.5,8,7.5,5],
  )
  @test res[:edge_data][!,[:x,:y]] == DataFrame(
    x = [3,3.3,2.5,3,1.75,2.15,1.25,2,.5,3.5,2.5,1.5,4.05,3.5,3.75,2.5,2.1,1.5,.5],
    y = [1,4,2,3,2,4,2.5,5,3,6,6,6,7,7,8,7.5,9,8,7.5],
  )
end # of curved edges

@testset "lsatree style" begin
  net = readnewick("((((a2,(a3)#H1),((#H1,(a5)#H2),#H2)),((a1)#H4)#H3),(((#H4,b1),#H3),(c2,c1)));")
  # to visualize the node indices:
  df = DataFrame(number = [n.number for n in net.node], index = [i for i in eachindex(net.node)])
  res = plot(net, showedgenumber=true, style=:lsatree, minimizeRD=0)
  @test res[:edge_data][[3,5,9,16,19],:y] ≈ # placement of (minor) hybrid edge annotation
    [3.871320343559643, 3.8284271247461903, 2.914213562373095, 7.742640687119286, 8.65685424949238]
  res = plot(net, nodelabel=df, style=:lsatree, curved=:minor, minimizeRD=0, preorder=false);
  @test res[:node_y_lo][12] == 8 # vertical bar for hybrid node
  @test res[:node_y_hi][12] == 9
end # of lsatree style

@testset "reticulate displacement" begin
  # without optimization: rd=3 with majortree, rd=6 with fulltree, rd=18.5 with lsatree
  net = readnewick("((((a2,(a3)#H1),((#H1,(a5)#H2),#H2)),((a1)#H4)#H3),(((#H4,b1),#H3),(c2,c1)));")
  preorder!(net)
  for (style, expected_rd) in ((:majortree, 3), (:fulltree, 6), (:lsatree, 18.5))
    # options: net, useedgelength, style, majorcurved, minimizeRD, preorder
    rd_minor = PhyloPlots.edgenode_coordinates(net, false, style, false, 0, false)[end] # curved=:minor / :none
    rd_both  = PhyloPlots.edgenode_coordinates(net, false, style, true,  0, false)[end] # curved=:both
    @test rd_minor ≈ expected_rd
    @test rd_both ≈ expected_rd # majorcurved does not change the reticulate displacement cost
  end
  # with optimization: rd=3, 5, 9.75
  for (style, expected_rd) in ((:majortree, 3), (:fulltree, 5), (:lsatree, 9.75))
    rd  = PhyloPlots.edgenode_coordinates(net, false, style, true,  8, false)[end] # curved=:both
    @test rd ≈ expected_rd
  end

  # The globally optimal RD for network below is 3.5, but the current
  # coordinate-descent algorithm cannot reach it because it only optimizes
  # one parent's child ordering at a time while keeping all others fixed.
  # Reaching the global optimum would require considering joint permutations
  # of multiple parents simultaneously.
  # The "local" optimal for the RD cost is in fact globally acceptable
  # because it has 0 crossing edges
  net = readnewick("((((A,B),((C)#H1,D)),(E,(F,#H1))),(((I)#H2,J),(G,H,#H2)));")
  preorder!(net)
  style = :lsatree
  # plot(net, style=:lsatree, minimizeRD=0)
  initial_rd = PhyloPlots.edgenode_coordinates(net, false, style, false, 0, false)[end]
  # plot(net, style=:lsatree, minimizeRD=8)
  final_rd   = PhyloPlots.edgenode_coordinates(net, false, style, false, 8, false)[end]
  @test final_rd < initial_rd # strict improvement over the un-optimized ordering
  @test final_rd ≈ 4.5        # the (non-global) local optimum reached by coordinate descent

  #= compare_heuristic(net, style)
  At each node with 3-8 children, and from the same starting state:
  compare the heuristic (local search from the current order)
  with the exhaustive search over all permutations of the node's children.
  The exhaustive search gives the best ordering at this node (others fixed),
  so the heuristic cannot do better, and should not do worse than the
  starting order. Returns the number of nodes with 3-8 children, and the
  number of those at which the heuristic found the optimal ordering.
  *warning*: run preorder!(net) prior
  =#
  function compare_heuristic(net, style)
    nidx = PhyloPlots.NetIndex(net)
    clw = PhyloPlots.prepare_cladewiseorder(net, nidx, style)
    ymin = 1.0; ymax = PhyloPlots.numberofyslots(net, clw, style==:fulltree)
    node_edge_y = (fill(NaN, net.numnodes), zeros(net.numnodes),
        zeros(net.numnodes), zeros(net.numedges), zeros(net.numedges))
    node_w = [(nn.leaf ? 1 : 0) for nn in net.node]
    PhyloPlots.setnodeweights!(node_w, net, nidx, style!=:fulltree)
    # less testing: overall RD after optimizing all nodes --not done
    # rd_x = PhyloPlots.optimize_reticulate_ordering!(node_edge_y, Ref(ymax), node_w,
    #    deepcopy(clw), net, nidx, style, false, 1.0, ymax, 8)
    # rd_h = PhyloPlots.optimize_reticulate_ordering!(node_edge_y, Ref(ymax), node_w,
    #    clw, net, nidx, style, false, 1.0, ymax, 1) # maxexhaustive=1 for heuristic always
    # more testing: node by node
    costRD!() = PhyloPlots.setY_reticulatedisplacement!(node_edge_y, Ref(ymax),
        node_w, clw, net, nidx, style==:lsatree, style==:fulltree, false, ymin, ymax)
    nnodes = 0; nopt = 0
    for ni in nidx.preorder2idx
      2 < length(get(clw, ni, ())) <= 8 || continue
      nnodes += 1
      original = copy(clw[ni])
      rd0 = costRD!()
      # exhaustive search
      rd_x = PhyloPlots.exhaustive_search_ordering!(copy(original), clw, rd0, ni, costRD!, copy(original))
      # heuristic, from the same starting state
      clw[ni] .= original
      rd_h = PhyloPlots.heuristic_search_ordering!(copy(original), clw, rd0, ni, costRD!, copy(original))
      # @test rd_h ≈ costRD!() # returned cost matches the final ordering
      @test rd_x <= rd_h + 1e-8
      @test rd_h <= rd0  + 1e-8
      nopt += (rd_h ≈ rd_x)
      clw[ni] .= original # back to original order before the next node
    end
    return nnodes, nopt
  end
  # nodes with 3 to 7 children, hybrids within and between clades
  nets = readnewick.([
    # "((A,(B)#H1,C,(D)#H2,E,F),(#H1,G,#H2,H,I),(J,K,L));",
    "((A,B,(C)#H1,D,(E)#H2),(F,G,H,#H2),(I,#H1,J),(K,L,M,N,O));",
    "(((A,B,C)#H1,D,E,F,G,H),(I,(J)#H2,K,L),(#H1,M,N),(#H2,O,P,Q,R),S);",
    # "((((A,B),(C)#H1,D,E),(F,#H1,G)),(((H)#H2,I,J,K),(L,#H2,M,N,O,P)));",
  ]); preorder!.(nets)
  for ntw in nets, style in (:majortree, :fulltree, :lsatree)
    nn, no = compare_heuristic(ntw, style)
    @test nn > 3
    @test no == nn
  end
  # harder: 6 clades at the root, each with 1-2 hybrid edges to other clades,
  # each net's root with 12 children in its LSA tree: too many for exhaustive search (12! = 479_001_600)
  nets = readnewick.([
    "((#H2,a1,c1),(a2,(b6)#H6,c2),((b1)#H1,a3,#H3,c3),(#H5,a4,c4),((b3)#H3,a5,#H4,(b5)#H5,c5),(c6,(b2)#H2,#H1,(b4)#H4,a6,#H6));",
    "((#H4,a1,c1),(#H2,c2,a2,(b3)#H3,(b6)#H6),(a3,(b5)#H5,c3),(a4,(b4)#H4,c4,(b1)#H1,#H6),(#H1,a5,c5,#H5),(a6,#H3,c6,(b2)#H2));",
    # "(((b3)#H3,c1,a1,#H5,#H4),(c2,(b2)#H2,a2,#H3),(a3,c3,#H6,#H1),((b6)#H6,(b5)#H5,c4,a4),(#H2,a5,(b1)#H1,c5),(c6,(b4)#H4,a6));",
    # "(((b6)#H6,a1,c1),(c2,#H4,(b1)#H1,#H6,a2),((b2)#H2,c3,#H5,a3),(a4,c4,#H3),((b4)#H4,a5,c5,(b3)#H3),(c6,#H1,a6,(b5)#H5,#H2));",
  ]); preorder!.(nets)
  ntotal = 0; nopttotal = 0
  for ntw in nets, style in (:majortree, :fulltree)
    nn, no = compare_heuristic(ntw, style)
    ntotal += nn; nopttotal += no
  end
  @test ntotal == 24 # 50 if all 4 nets are used
  @test nopttotal >= 22 # 46? if all 4 nets are used
end # of heuristic vs exhaustive

end
