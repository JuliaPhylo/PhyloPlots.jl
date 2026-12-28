"""
    NetIndex(net::HybridNetwork)

Lookup tables between nodes, edges, and their indices in `net.node`,
`net.edge` and `net.vec_node`, to avoid repeated linear searches.

- `nodeidx[n]`: index of node `n` in `net.node`
- `edgeidx[e]`: index of edge `e` in `net.edge`
- `preorder2idx[i]`: index in `net.node` of `net.vec_node[i]`
- `idx2preorder[ni]`: index in `net.vec_node` of `net.node[ni]`

**Warning**: assume that `net` is already preordered, that is,
with its nodes listed in a preorder in `net.vec_node`.
The tables become invalid if `net.node`, `net.edge` or `net.vec_node` change.
"""
struct NetIndex
    nodeidx::IdDict{PhyloNetworks.Node,Int}
    edgeidx::IdDict{PhyloNetworks.Edge,Int}
    preorder2idx::Vector{Int}
    idx2preorder::Vector{Int}
end
function NetIndex(net::HybridNetwork)
    nodeidx = IdDict{PhyloNetworks.Node,Int}(n => i for (i,n) in enumerate(net.node))
    edgeidx = IdDict{PhyloNetworks.Edge,Int}(e => i for (i,e) in enumerate(net.edge))
    preorder2idx = [nodeidx[n] for n in net.vec_node]
    return NetIndex(nodeidx, edgeidx, preorder2idx, invperm(preorder2idx))
end

"""
    edgenode_coordinates(
        net::HybridNetwork,
        useedgelength::Bool,
        style::Symbol,
        majorcurved::Bool,
        minimizeRD::Real,
        preorder::Bool=true,
    )

Calculate coordinates of edges segments and node midpoints & segments,
that can be used later for plotting.

Actually modifies some (minor) attributes of the network, as it calls
`directedges!` and `preorder!`, unless with argument `preorder=false`.

output: tuple with the following elements, in which the order of
nodes corresponds to the order in `net.node`, and the order of
edges corresponds to that in `net.edge` (filtered to minor edges as needed).

1. `edge_xB`: x coordinate for the Beginning and ...
2. `edge_xE`: ...  End of each edge, in the same order as in `net.edge`
3. `edge_yB`: y coordinate for edges, Begin ...
4. `edge_yE`: ... and End.
   * Each major edge is drawn as a horizontal line if `majorcurved` is false,
     and curved otherwise. This choice affects the beginning `yB` of hybrid edges;
     and the `node_yB/E` interval of node segments, which covers the y positions
     of a node's children drawn as straight line only.
   * Minor hybrid edges are drawn as:
     + a single diagonal segment (straight or curved) in the `:fulltree` style,
     + or as 2 connected segments otherwise: one horizontal whose length on
       the x axis can be used to represent the edge length, and the other
       diagonal (straight or curved) to connect the horizontal segment
       to the child node.

   `edge_*` contains the coordinates for the horizontal segment only, which is
   reduced to a single point (Begin = End) with the `:fulltree` style.
   `minoredge_*` (see below) contains information for the diagonal segment.
   Agreed, `edge_yB` = `edge_yE` always (relic from before v0.3:
   no minoredge output back then, and simple diagonal lines only)
5. `node_x`: x and ...
6. `node_y`: ... y coordinate along the vertical bar that represents a node.
   The (or each) parent edge of the node connects to this central point,
   but the node itself is drawn as a vertical bar connected to all it children edges.
   order: same as in `net.node`
7. `node_yB`: y coordinates of the Beginning and the ...
8. `node_yE`: ... End of the vertical bar representing each node.
   The x coordinate (Begin & End) of the end points of the vertical bar is
   the same as that of the mid-point, given by `node_x`.
9. `minoredge_xB`: x coordinate for the Beginning and ...
10. `minoredge_xE`: ... End of the diagonal segment of each minor hybrid edge,
   in the same order as in `filter(e -> !e.ismajor, net.edge)`.
11. `minoredge_yB`: y coordinate for the beginning and ...
12. `minoredge_yE`: ... end of the diagonal segment of each minor hybrid edge.
13-16. `xmin`, `xmax`, `ymin`, `ymax`: ranges for the x and y axes.
17. `rdisplacement`: reticulate displacement, as defined in
    [Huson (2025)](https://doi.org/10.1371/journal.pcbi.1013805),
    a proxy to measure how much hybrid edges may cross other edges.
"""
function edgenode_coordinates(
    net::HybridNetwork,
    useedgelength::Bool,
    style::Symbol,
    majorcurved::Bool,
    minimizeRD::Real,
    preorder::Bool=true,
)
    lsatree  = (style == :lsatree)
    fulltree = (style == :fulltree)
    usedirecthybridline = !fulltree
    if preorder
      try
        directedges!(net)   # to update ischild1
      catch e
        if isa(e, PhyloNetworks.RootMismatch)
            e = PhyloNetworks.RootMismatch( e.msg * "\nPlease change the root, perhaps using rootatnode! or rootatedge!")
        end
        rethrow(e)
      end
      preorder!(net)       # to update net.vec_node: true pre-ordering
    end
    nidx = NetIndex(net)

    # determine y for each node = y of its parent edge: post-order traversal
    # also [yB,yE] for each internal node: range of y's of all children nodes
    # y max is the numtaxa + number of "extra leaves" (nodes with no major child,
    # or corners, depending on style): computed from cladewise_node2children,
    # built now so both this budget and the traversal below can use it.
    ymin = 1.0;
    cladewise_node2children = prepare_cladewiseorder(net, nidx, style)
    ymax = numberofyslots(net, cladewise_node2children, fulltree)

    node_y  = fill(NaN, net.numnodes) # order: in net.nodes, *!not in vec_node!*
    # NaN: not computed yet
    node_yB = zeros(Float64,net.numnodes) # min (B=begin) and max (E=end)
    node_yE = zeros(Float64,net.numnodes) #   of at children's nodes
    edge_yB = zeros(Float64,net.numedges) # yE of edge = y of child node
    edge_yE = Vector{Float64}(undef, net.numedges)
    node_w = [(nn.leaf ? 1 : 0) for nn in net.node] # weight: number of descendant tips

    # follow cladewise order along some tree, to set
    # node_y of leaves (in that tree) and edge_y[BE] of minor hybrid edges
    leafYcoordinates_cladewiseorder!(
        (node_y, node_yB, node_yE, edge_yB, edge_yE), Ref(ymax), # modified
        cladewise_node2children, net, fulltree)
    setnodeweights!(node_w, net, nidx, usedirecthybridline)
    internalYcoordinates!((node_y, node_yB, node_yE), node_w, edge_yB,
        net, nidx, usedirecthybridline, majorcurved, ymin, ymax)
    rdisplacement = reticulatedisplacement(node_y, edge_yB, net, nidx, lsatree, fulltree)

    if minimizeRD > 0
        rdisplacement = optimize_reticulate_ordering!(
            (node_y, node_yB, node_yE, edge_yB, edge_yE), Ref(ymax), node_w,
            cladewise_node2children, net, nidx, style, majorcurved, ymin, ymax,
            minimizeRD)
    end

    # setting branch lengths for plotting
    elenCalculate = !useedgelength
    if useedgelength
        allBLmissing = true; nonBLmissing = true;
        for e in net.edge
            if (nonBLmissing && e.length==-1.0) nonBLmissing=false; end
            if (allBLmissing && e.length!=-1.0) allBLmissing=false; end
        end
        if allBLmissing
            println("All edge lengths are missing, won't be used for plotting.")
            elenCalculate = true
        end
        if !nonBLmissing && !allBLmissing # not all, but some are missing
            @warn "At least one non-missing edge length: plotting any missing length as 1.0"
        end
    end
    elen = Float64[] # edge lengths to be used for plotting. same order as net.edge.
    if elenCalculate
        # setting elen such that the age of each node = 1 + age of oldest child
        # (including minor hybrid edges): need true post-ordering.
        # calculating node ages first, elen will be calculated later.
        elen     = zeros(Float64,net.numedges)
        node_age = zeros(Float64,net.numnodes)
        for ni in Iterators.reverse(nidx.preorder2idx) # post-order traversal
            nn = net.node[ni]
            nn.leaf && continue
            for e in nn.edge # loop over children only
                nn == getparent(e) || continue
                node_age[ni] = max(node_age[ni],
                    1 + node_age[nidx.nodeidx[getchild(e)]])
            end
        end
    else
        for e in net.edge
            push!(elen, (e.length==-1.0 ? 1.0 : e.length))
        end
    end

    # determine xB,xE for each edge: pre-order traversal, uses branch lengths
    # then x and yB,yE for each node: x=xE of parent edge
    xmin = 0.0; ## was 1.0 in v2.1.0 and earlier
    xmax = xmin
    node_x  = zeros(Float64,net.numnodes) # order: in net.nodes, *!not in vec_node!*
    edge_xB = zeros(Float64,net.numedges) # min (B=begin) and max (E=end)
    edge_xE = zeros(Float64,net.numedges) # xE-xB = edge length
    node_x[net.rooti] = xmin # root node: x=xmin=0
    for i in 2:length(net.node)           # true pre-order, skipping the root (i=1)
        ni = nidx.preorder2idx[i]
        ee = getparentedge(net.node[ni])
        ei = nidx.edgeidx[ee] # index of major parent edge of current node
        pni = nidx.nodeidx[getparent(ee)] # parent node index
        edge_yE[ei] = node_y[ni]
        edge_yB[ei] = (majorcurved && ee.hybrid ? node_y[pni] : edge_yE[ei] )
        edge_xB[ei] = node_x[pni]
        if elenCalculate
            elen[ei] = node_age[pni] - node_age[ni]
        end
        edge_xE[ei] = edge_xB[ei] + elen[ei]
        node_x[ni] = edge_xE[ei]
    end

    # coordinates of the diagonal lines that connect hybrid edges with their targets
    minoredge_xB = Float64[]
    minoredge_xE = Float64[]
    minoredge_yB = Float64[]
    minoredge_yE = Float64[]

    for (i, e) in enumerate(net.edge) # minor hybrid edges: arrow (& trivial segment)
        e.ismajor && continue # skip major edges
        cni = nidx.nodeidx[getchild(e)] # indices of child and parent nodes
        pni = nidx.nodeidx[getparent(e)]
        edge_xB[i] = node_x[pni]
        edge_xE[i] = (usedirecthybridline ? edge_xB[i] :
                        (useedgelength ? edge_xB[i] + elen[i] : node_x[cni]))
        if usedirecthybridline # trivial horizontal segment: reduced to a point
            edge_yB[i] = node_y[pni]
            edge_yE[i] = edge_yB[i]
        end
        x0 = edge_xE[i];  y0 = edge_yE[i]
        x2 = node_x[cni]; y2 = node_y[cni]
        push!(minoredge_xB, x0); push!(minoredge_yB, y0)
        push!(minoredge_xE, x2); push!(minoredge_yE, y2)
        #@show i; @show net.edge[i]; @show pni; @show net.node[pni]; @show cni; @show net.node[cni]
    end

    xmax = max(xmax, edge_xE...)

    #@show node_x;  @show node_yB; @show node_y;  @show node_yE
    #@show edge_xB; @show edge_xE; @show edge_yB; @show edge_yE
    return edge_xB, edge_xE, edge_yB, edge_yE,
           node_x, node_y, node_yB, node_yE,
           minoredge_xB, minoredge_xE, minoredge_yB, minoredge_yE,
           xmin, xmax, ymin, ymax, rdisplacement
end


"""
    quadraticbezier_control(x0, y0, x2, y2, bend, rtol=1e-10)

Coordinates of point P1 to serve as middle control point for a quadratic
Bézier curve between the anchor points P0 = (x0,y0) and P2 = (x2,y2).
- P1 = (x0,y2) if x0 ≤ x2, which is most frequent
  (i.e. when not using branch lengths, or if the network is time-consistent).
- P1 = (x2,y0) if x0 > x2, which looks like the edge goes back in time.

If P1≈P0 (P0 → P2 is horizontal) or if P1≈P2 (P0 → P2 is vertical),
then the Bézier curve is almost straight. In this case:
- if P1≈P2 (vertical) or if `bend` is not 0, `(missing, missing)` is returned
- if `bend==0` and if P1≈P2 (the default Bézier curve would be horizontal),
  then `((x0+x2)/2, y2 + bend)` is returned to force a bend.
"""
function quadraticbezier_control(
    x0::Real,
    y0::Real,
    x2::Real,
    y2::Real,
    bend::Real,
    rtol=1e-10,
)
    dy = abs(y2 - y0) # d(P1,P0)
    dx = abs(x2 - x0) # d(P1,P2)
    if dy < rtol * dx
        if bend==0
            return (missing,missing)
        else
            return ((x0+x2)/2, y2 - bend)
        end
    end
    if dx < rtol * dy
        return (missing,missing)
    end
    return (x0>x2 ? (x2,y0) : (x0,y2))
end

"""
    quadraticbezier_midpoint(x0, y0, x2, y2, bend)

Midpoint around the Bézier curve from [`quadraticbezier_control`](@ref),
with `x = (x0+x2)/2`. In most cases, the Bézier control point is (x0,y2)
and the midpoint is at time `t=1/sqrt(2)`.
It is at `t=1/2` if a bent is forced to avoid a straight horizontal curve.
"""
function quadraticbezier_midpoint(x0, y0, x2, y2, bend)
    xmid = (x0 + x2)/2
    x1,y1 = quadraticbezier_control(x0,y0, x2,y2, bend)
    ymid = (ismissing(x1) ? (y0 + y2)/2 :
        (x1==x0 ? # then take Bézier at t =   1/sqrt(2)
            0.085786437626905*y0 + 0.4142135623730951*y1 + y2/2 :
        (y1==y0 ? # then take Bézier at t = 1-1/sqrt(2)
            0.085786437626905*y2 + 0.4142135623730951*y1 + y0/2 :
            y0/4 + y1/2 + y2/4))) # take Bézier at t=1/2
    return (xmid, ymid)
end

"""
    check_nodedataframe(net, nodelabel)

Check data frame for node annotations:
- check that the data has at least 2 columns (if it has any)
- check that the first column has integers (to serve as node numbers)
- remove rows with no node numbers
- warning if some node numbers in the data are not in the network.
"""
function check_nodedataframe(
    net::HybridNetwork,
    nodelabel::DataFrame
)
    labelnodes = size(nodelabel,1)>0
    if (labelnodes && (size(nodelabel,2)<2 ||
            !(nonmissingtype(eltype(nodelabel[!,1])) <: Integer)))
        @warn "nodelabel should have 2+ columns, the first one giving the node numbers (Integer)"
        labelnodes = false
    end
    if labelnodes # remove rows with no node number, check if at least one row remains
        nodelabel = filter(row->!ismissing(row[1]), nodelabel) # creates a copy: don't modify the user's df
        labelnodes = size(nodelabel,1)>0
    end
    if labelnodes
      tmp = setdiff(nodelabel[!,1], [n.number for n in net.node])
      if length(tmp)>0
        msg = "Some node numbers in the nodelabel data frame are not found in the network:\n"
        for a in tmp msg *= string(" ",a); end
        @warn msg
      end
    end
    return(labelnodes, nodelabel)
end

"""
    prepare_nodedataframe(net, nodelabel::DataFrame,
        shownodenumber::Bool, shownodename::Bool, labelnodes::Bool,
        node_x, node_y)

Make data frame for node annotation. `node_*` should be Float64 vectors.
`nodelabel` should have columns as required by [`check_nodedataframe`](@ref).
`shownodename` is to show the name of internal nodes.
Leaf names are always included.

Columns of output data frame:
- x, y: coordinates on the plots (from `node_*`)
- name: node name
- num: node number
- lab: node label
- lea: is leaf?
"""
function prepare_nodedataframe(
    net::HybridNetwork,
    nodelabel::AbstractDataFrame,
    shownodenumber::Bool,
    shownodename::Bool,
    labelnodes::Bool,
    node_x::Array{Float64,1},
    node_y::Array{Float64,1}
)
    nrows = (shownodenumber || shownodename || labelnodes ? net.numnodes : net.numtaxa)
    ndf = DataFrame(:name => Vector{String}(undef,nrows),
        :num => Vector{String}(undef,nrows), :lab => fill(""::String,nrows),
        :lea => Vector{Bool}(  undef,nrows), :x => Vector{Float64}( undef,nrows),
        :y => Vector{Float64}( undef,nrows), copycols=false)
    j=1
    for i=1:net.numnodes
    if net.node[i].leaf  || shownodenumber || shownodename || labelnodes
        ndf[j,:name] = net.node[i].name
        ndf[j,:num] = string(net.node[i].number)
        if labelnodes
          jn = findfirst(isequal(net.node[i].number), nodelabel[!,1])
          ndf[j,:lab] = (jn===nothing || ismissing(nodelabel[jn,2]) ? "" :  # node label not in table or missing
            (nonmissingtype(eltype(nodelabel[!,2])) <: AbstractFloat ?
              @sprintf("%0.3g",nodelabel[jn,2]) : string(nodelabel[jn,2])))
        end
        ndf[j,:lea] = net.node[i].leaf
        ndf[j,:y] = node_y[i]
        ndf[j,:x] = node_x[i]
        j += 1
    end
    end
    # @show ndf
    return(ndf)
end

"""
    prepare_edgedataframe(net, edgelabel::DataFrame, style::Symbol,
        edge_xB, edge_xE, edge_yB, edge_yE,
        minoredge_xB, minoredge_xE, minoredge_yB, minoredge_yE,
        curved, bend)

Check data frame for edge annotation.
`edge_*`: Float64 vectors giving the coordinates for the beginning and end of edges.
Return data frame with columns
- x, y: coordinates on the plots
- len: node name
- gam: gamma (inheritance value)
- num: node number
- lab: node label
- hyb: is hybrid?
- min: is minor?
"""
function prepare_edgedataframe(
    net::HybridNetwork,
    edgelabel::AbstractDataFrame,
    style::Symbol,
    edge_xB::Array{Float64,1},
    edge_xE::Array{Float64,1},
    edge_yB::Array{Float64,1},
    edge_yE::Array{Float64,1},
    minoredge_xB::Array{Float64,1},
    minoredge_xE::Array{Float64,1},
    minoredge_yB::Array{Float64,1},
    minoredge_yE::Array{Float64,1},
    curved::Symbol,
    bend::Real,
)
    nrows = net.numedges
    edf = DataFrame(:len => Vector{String}(undef,nrows),
        :gam => Vector{String}(undef,nrows), :num => Vector{String}(undef,nrows),
        :lab => fill(""::String,nrows),      :hyb => Vector{Bool}(undef,nrows),
        :min => Vector{Bool}(  undef,nrows), :x => Vector{Float64}(undef,nrows),
        :y  => Vector{Float64}(undef,nrows), copycols=false)
    labeledges = size(edgelabel,1)>0
    if (labeledges && (size(edgelabel,2)<2 ||
            !(nonmissingtype(eltype(edgelabel[!,1])) <: Integer)))
        @warn "edgelabel should have 2+ columns, the first one giving the edge numbers (Integer)"
        labeledges = false
    end
    if labeledges # remove rows with no edge number and check if at least one remains
        edgelabel = filter(row->!ismissing(row[1]), edgelabel) # creates a copy: don't modify the user's df
        labeledges = size(edgelabel,1)>0
    end
    if labeledges
      tmp = setdiff(edgelabel[!,1], [e.number for e in net.edge])
      if length(tmp)>0
        msg = "Some edge numbers in the edgelabel data frame are not found in the network:\n"
        for a in tmp msg *= string(" ",a); end
        @warn msg
      end
    end
    j=1   # index of row in edf
    imh=1 # index of minor hybrid edge in filter(ee -> !ee.ismajor, net.edge)
    for i = 1:length(net.edge)
        ee = net.edge[i]
        edf[j,:len] = (ee.length==-1.0 ? "" : @sprintf("%0.3g",ee.length))
        # @sprintf("%c=%0.3g",'γ',ee.length)
        edf[j,:gam] = (ee.gamma==-1.0  ? "" : @sprintf("%0.3g",ee.gamma))
        edf[j,:num] = string(ee.number)
        if labeledges
            je = findfirst(isequal(ee.number), edgelabel[!,1])
            edf[j,:lab] = (je===nothing || ismissing(edgelabel[je,2]) ? "" :  # edge label not found in table
            (nonmissingtype(eltype(edgelabel[!,2])) <: AbstractFloat ?
                @sprintf("%0.3g",edgelabel[je,2]) : string(edgelabel[je,2])))
        end
        edf[j,:hyb] = ee.hybrid
        edf[j,:min] = !ee.ismajor
        if ee.ismajor || style == :fulltree # use first segment
            x0,y0, x2,y2 = (edge_xB[i], edge_yB[i], edge_xE[i], edge_yE[i])
        else # minor edge, use second segment (arrow)
            x0,y0, x2,y2 = (minoredge_xB[imh], minoredge_yB[imh],
                            minoredge_xE[imh], minoredge_yE[imh])
            imh += 1
        end
        if curved==:none || !ee.hybrid || (ee.ismajor && curved != :both) ||
                (!ee.ismajor && style == :fulltree)
            edf[j,:x] = (x0 + x2)/2
            edf[j,:y] = (y0 + y2)/2
        else # mid-point depends on the Bézier control point
            edf[j,:x], edf[j,:y] = quadraticbezier_midpoint(x0,y0, x2,y2, (ee.ismajor ? 0 : bend))
        end
        j += 1
    end
    # @show edf
    return labeledges, edf
end

"""
    prepare_LSAtreetraversal(net::HybridNetwork, nidx::NetIndex)

Dictionary `lsa2hybrid`, mapping `lsa_i => [h_i's...]` mapping
the index of each node that is the LSA of some hybrid's parents
to the vector of these hybrids' indices. Indices are in `net.node`.

Also, the network is modified:
for each hybrid node `h` in `net`, `h.prev` stores its parents' LSA node.

The LSA (least stable ancestor) of a set `X` of nodes (here the parents
of a given hybrid) is the lowest node `n` with the following property:
*any* path between the root and any `x ∈ X` must go through `n`.

In `:lsatree` plotting, the LSA "backbone" tree is used to assign
y coordinates to leaves and hybrid nodes, as described by
[Huson (2025)](https://doi.org/10.1371/journal.pcbi.1013805).
In this LSA backbone, all hybrid edges are removed. Each hybrid node is
connected to its parents' LSA (in the original network) by a new edge.

**Warning**: assume that `net` is already preordered, that is,
with its nodes listed in a preorder in `net.vec_node`;
and that `nidx` is its up-to-date [`NetIndex`](@ref PhyloPlots.NetIndex).
"""
function prepare_LSAtreetraversal(net::HybridNetwork, nidx::NetIndex)
    lsaM = leaststableancestor_matrix(net, false)[:all] # do not preorder again
    # leaststableancestor_matrix requires PhyloNetworks v1.3
    # get LSA(parents(n)) for each hybrid node n
    lsa2hybrid = Dict{Int, Vector{Int}}()
    for (ni,nn) in enumerate(net.node)
        nn.hybrid || continue
        # switch to indices in net.vec_node
        lsa_i = nidx.idx2preorder[ni]
        for e in nn.edge # loop over parents of nn only
            getchild(e) === nn || continue
            pi_inlsaM = nidx.idx2preorder[nidx.nodeidx[getparent(e)]]
            newlsa = lsaM[lsa_i, pi_inlsaM]
            lsa_i = nidx.idx2preorder[nidx.nodeidx[newlsa]]
        end
        # back to indices in net.node
        lsa_ni = nidx.preorder2idx[lsa_i]
        nn.prev = net.node[lsa_ni]
        push!(get!(lsa2hybrid, lsa_ni, Int[]), ni)
    end
    return lsa2hybrid
end

"""
    prepare_cladewiseorder(net::HybridNetwork, nidx::NetIndex, style::Symbol)

Dictionary `d` mapping each internal node index to the vector of children indices,
where 'internal' and 'children' correspond to the tree defined by `net`
and the `style`; and where indices are in `net.node`.
- `:majortree` style: tree obtained by removing all minor hybrid edges in `net`
- `:fulltree` style: tree obtained by creating a new leaf for each minor hybrid edge,
  whose name is that of the hybrid node. A hybrid with `p` parents is then represented
  as an internal node (the hybrid node itself) along the major hybrid edge, and by
  `p-1` fake leaves (or "corners" in the plot) sharing the same name.
- `:lsatree`: tree obtained by removing all hybrid edges, then connecting each
  original hybrid node to the LSA of its parents in `net`.

For each node with index `ni`, `d[ni]` is a vector containing the following tuple:
- (child node index, `true`) for the major tree & LSA tree styles
- (child node/edge index, is major edge?) for the full tree style
  where the second entry is a boolean: true if child via a major edge,
  false if child via a minor edge, that is, a corner / fake leaf.
  For such a child, the index is that of the minor hybrid child *edge*,
  and this index is in `net.edge`.

**Warning**: assume that `net` is already preordered, that is,
with its nodes listed in a preorder in `net.vec_node`
"""
function prepare_cladewiseorder(
    net::HybridNetwork,
    nidx::NetIndex,
    style::Symbol
)
    lsa2hybrid = (style == :lsatree ? prepare_LSAtreetraversal(net, nidx) : nothing)
    fulltree = (style == :fulltree)
    childType = Tuple{Int,Bool}
    node2childvec = Dict{Int,Vector{childType}}()
    cladewise_stack = [net.rooti]
    while !isempty(cladewise_stack)
        pni = pop!(cladewise_stack) # deliberate choice over shift! for cladewise order
        pn = net.node[pni]
        for ce in pn.edge # loop over children edges
            cn = getchild(ce)
            cn !== pn || continue
            # add child to the list of pni's children, and
            # push the appropriate children to the stack
            if ce.ismajor
                if !(style == :lsatree && ce.hybrid)
                    ni = nidx.nodeidx[cn]
                    # push first for first-in first-out: we will iterate from first to last
                    pushfirst!(get!(node2childvec, pni, childType[]), (ni, true))
                    push!(cladewise_stack, ni)
                end
            elseif fulltree
                ei = nidx.edgeidx[ce]
                pushfirst!(get!(node2childvec, pni, childType[]), (ei, false))
            end
        end
        if style == :lsatree  && haskey(lsa2hybrid, pni)
            # pn = lsa(h) for some hybrid h: push h to stack
            for h_ni in lsa2hybrid[pni]
                pushfirst!(get!(node2childvec, pni, childType[]), (h_ni, true))
                push!(cladewise_stack, h_ni)
            end
       end
    end
    return node2childvec
end

"""
    numberofyslots(net, cladewise_node2children, fulltree::Bool)

Number of y positions needed in the drawing, to be used as maximum y value
(the minimum being 1): number of leaves in the traversal tree encoded by
`cladewise_node2children`, as built by [`prepare_cladewiseorder`](@ref).
These are the leaves in `net`, plus:
- under the `:fulltree` style: one "corner" for each minor hybrid edge;
- otherwise (`:majortree` or `:lsatree`): each non-leaf node with no entry
  in `cladewise_node2children` (no major child, or for `:lsatree`, no
  non-hybrid child). Such a node is treated like a leaf in the traversal,
  so it needs its own slot too.
"""
function numberofyslots(net::HybridNetwork, cladewise_node2children::Dict, fulltree::Bool)
    ymax = net.numtaxa
    if fulltree
        ymax += sum(!e.ismajor for e in net.edge)
    else
        ymax += count(((i,n),) -> !n.leaf && !haskey(cladewise_node2children, i),
                       enumerate(net.node))
    end
    return ymax
end

"""
    leafYcoordinates_cladewiseorder!(node_edge_y, nexty::Base.RefValue,
        cladewisedict, net, fulltree)

Set the node y-axis coordinates of leaves, and the edge y-axis coordinates of
minor diagonal segments (placement of "corners", or fake leaves, for
minor hybrid edges) under the full tree style.

The first 2 arguments are modified.
- `node_edge_y` is a tuple of 5 vectors: `(node_y, node_yB, node_yE, edge_yB, edge_yE)`.
- `nexty` is a running counter for vertical spacing,
  decremented by 1 each time a leaf or a minor-edge corner is assigned.
"""
function leafYcoordinates_cladewiseorder!(
    node_edge_y,
    nexty::Base.RefValue,
    cladewisedict::Dict,
    net::HybridNetwork,
    fulltree::Bool
)
    leafYcoordinates_cladewiseorder!(node_edge_y, nexty, net.rooti, cladewisedict, net, fulltree)
end
function leafYcoordinates_cladewiseorder!(
    node_edge_y,
    nexty::Base.RefValue,
    pni::Int, # node index in net.node, and in y vectors
    cladewisedict::Dict,
    net::HybridNetwork,
    fulltree::Bool,
)
    node_y, node_yB, node_yE, edge_yB, edge_yE = node_edge_y
    if haskey(cladewisedict, pni) # parent node: not a leaf in traversal tree
        for (ni,ismajor) in cladewisedict[pni]
            if ismajor
                leafYcoordinates_cladewiseorder!(node_edge_y, nexty, ni, cladewisedict, net, fulltree)
            else # fake leaf, corner edge: stop recursion, assign next y
                edge_yB[ni] = nexty[]
                edge_yE[ni] = nexty[]
                nexty[] -= 1
            end
        end
    else # leaf in the traversal tree: stop recursion; assign the next y
        node_y[ pni] = nexty[]
        node_yB[pni] = nexty[]
        node_yE[pni] = nexty[]
        nexty[] -= 1
    end
end

"""
Modify `node_w` in place, to hold, for each node `n`:
- 1 if `n` is a leaf (assumed already initialized)
- 1 if `n` is an internal node without any outgoing major edge
  if `usedirecthybridline` is true
- otherwise: the sum of the weights over all children edges of `n`
  where edge `e = (n,u)` contributes
  * the weight of `u` if `e` is major
  * 0 if `e` is minor and `usedirecthybridline` is true
  * 1 if `e` is minor and `usedirecthybridline` is false
    (this child of `e` being a fake corner / leaf duplicating the hybrid)

`usedirecthybridline` means that minor hybrid edges are *not* drawn
with their own horizontal segment. Otherwise, any minor edge is
represented by a horizontal segment (possibly proportional to its length)
ending in a "fake" corner that is later linked to the hybrid node that
it duplicates.

These node weights do not depend on the ordering in which a node's children
are positioned in the drawing.
"""
function setnodeweights!(
    node_w::AbstractArray,
    net::HybridNetwork,
    nidx::NetIndex,
    usedirecthybridline::Bool
)
    for ni in Iterators.reverse(nidx.preorder2idx) # post-order
        nn = net.node[ni]
        nn.leaf && continue
        nomajorchild = usedirecthybridline # for this node in particular
        for e in nn.edge
            if nn == getparent(e) # if e = child of node
                if usedirecthybridline # unbroken one-segment hybrid lines
                    if e.ismajor
                        nomajorchild = false # found a child edge that is a major edge
                        ci = nidx.nodeidx[getchild(e)]
                        node_w[ni] += node_w[ci]
                    end
                else
                    if e.ismajor
                        ci = nidx.nodeidx[getchild(e)]
                        node_w[ni] += node_w[ci]
                    else
                        node_w[ni] += 1
                    end
                end
            end
        end
        if nomajorchild # 0 children edges or are all minor hybrids.
            # this node still occupies one position slot for its ancestors'
            # weighted averages, like a leaf: weight 1
            node_w[ni] = 1
        end
    end
end


"""
    internalYcoordinates!(node_y_yB_yE, node_w, edge_yB, net, nidx,
                          usedirecthybridline, majorcurved, ymin, ymax)

Set the node y-axis coordinate of each internal node, along with its
[yB,yE] range (used to draw the node's vertical bar), by post-order
traversal of `net.vec_node`.

The first argument is a tuple `(node_y, node_yB, node_yE, node_w)`,
all of which are modified.
"""
function internalYcoordinates!(
    node_y_yB_yE, # modified
    node_w,   # not modified
    edge_yB::Vector{Float64},
    net::HybridNetwork,
    nidx::NetIndex,
    usedirecthybridline::Bool,
    majorcurved::Bool,
    ymin::Real,
    ymax::Real,
)
    node_y, node_yB, node_yE = node_y_yB_yE
    # set node_y of internal nodes: follow post-order
    for ni in Iterators.reverse(nidx.preorder2idx) # post-order
        nn = net.node[ni]
        nn.leaf && continue
        setnode_y = isnan(node_y[ni])
        if setnode_y # otherwise yB/yE already initialized at node_y
            node_yB[ni] = ymax
            node_yE[ni] = ymin
            node_y[ni]  = 0.0 # initialize: weighted average of children's y
        end
        minor_yB  = ymax; minor_yE  = ymin;
        nomajorchild = usedirecthybridline # only use this var if using simple hybrid lines
        for e in nn.edge
            if nn == getparent(e) # if e = child of node
                if usedirecthybridline # unbroken one-segment hybrid lines
                    if e.ismajor || nomajorchild
                        cc = getchild(e)
                        ci = nidx.nodeidx[cc]
                        cy = node_y[ci]
                        !isnan(cy) || error("child $(cc.number) has not been visited before node $(nn.number).")
                    end
                    if e.ismajor
                        nomajorchild = false # we found a child edge that is a major edge
                        if !majorcurved || !e.hybrid
                            node_yB[ni] = min(node_yB[ni], cy)
                            node_yE[ni] = max(node_yE[ni], cy)
                        end
                        if setnode_y
                            node_y[ni] += node_w[ci] * cy # running average; was initialized at 0
                        end
                    elseif nomajorchild # e is minor edge, and no major found so far
                        minor_yB = min(minor_yB, cy)
                        minor_yE = max(minor_yE, cy)
                    end
                else
                    if e.ismajor
                        cc = getchild(e)
                        ci = nidx.nodeidx[cc]
                        if setnode_y
                            cy = node_y[ci]
                            !isnan(cy) || error("child $(cc.number) has not been visited before node $(nn.number).")
                            node_y[ni] += node_w[ci] * cy
                        end
                    else
                        if setnode_y
                            cy = edge_yB[nidx.edgeidx[e]]
                            node_y[ni] += cy
                        end
                    end
                    if !majorcurved || !e.ismajor || !e.hybrid
                        node_yB[ni] = min(node_yB[ni], cy)
                        node_yE[ni] = max(node_yE[ni], cy)
                    end
                end
            end
        end
        if nomajorchild # children edges are all minor hybrids (or none at all)
            if minor_yB == minor_yE # one single child. jitter by 0.1 to make the plot readable
                minor_yB += (minor_yB < (ymax+ymin)/2 ? 0.1 : -0.1)
                minor_yE = minor_yB
            end
            node_yB[ni] = minor_yB
            node_yE[ni] = minor_yE
            if setnode_y
                node_y[ni]  = (minor_yB + minor_yE)/2
            end
        elseif setnode_y
            # node_y[ni] = (node_yB[ni]+node_yE[ni])/2 ## v2.1.0 and earlier
            node_y[ni] /= node_w[ni] # weight > 0 necessarily if !nomajorchild
        end
        if majorcurved
            node_yB[ni] = min(node_yB[ni], node_y[ni])
            node_yE[ni] = max(node_yE[ni], node_y[ni])
        end
        if nomajorchild #since the minor edges are leaving from the center of the node's y pos.
            node_yB[ni] = node_y[ni]
            node_yE[ni] = node_y[ni]
        end
    end
end

"""
    reticulatedisplacement(node_y::AbstractVector, edge_y::AbstractVector,
        net::HybridNetwork, nidx::NetIndex, lsatree::Bool, fulltree::Bool)

Reticulate displacement (RD) cost of a network drawing:
the sum, over some hybrid edges `e=(v,w)` of the vertical distance `|y(v) - y(w)|`
between the edge's parent `v` and child `w`. This cost was introduced by
[Huson (2025)](https://doi.org/10.1371/journal.pcbi.1013805).
- If `lsatree` is true, all hybrid edges are considered in the sum
  (the "combining view" in Huson (2025));
- otherwise, only minor hybrid edges are considered ("transfer view").

This cost measures the vertical stretching of hybrid lines.
It is used as a proxy for the number of crossing edges in the drawing,
with a smaller cost associated with fewer crossing edges.
"""
function reticulatedisplacement(
    node_y::AbstractVector{<:Real},
    edge_yB::AbstractVector{<:Real},
    net::HybridNetwork,
    nidx::NetIndex,
    lsatree::Bool,
    fulltree::Bool,
)
    rd = 0.0
    for (wi, hn) in enumerate(net.node)
        hn.hybrid || continue
        for e in hn.edge # loop over parent (hybrid) edges of hn
            getchild(e) === hn || continue
            lsatree || !e.ismajor || continue # lsa tree or minor hybrid edges only
            if !e.ismajor && fulltree # then y-value of corner stored in edge_y
                vy = edge_yB[nidx.edgeidx[e]]
            else # not a corner / fake minor leaf: y-value stored in parent node
                vy = node_y[nidx.nodeidx[getparent(e)]]
            end
            rd += abs(vy - node_y[wi])
            # @info "edge $(e.number) to y=$(node_y[wi]): cost $(abs(vy - node_y[wi]))"
        end
    end
    return rd
end

"""
    setY_reticulatedisplacement!

1. Set the y coordinates of leaves, internal nodes and edge "corners"
   based on the clade-wise ordering of each node's children in the traversal tree,
   stored in dictionary `cladewisedict`
2 then output the resulting reticulate displacement.
"""
function setY_reticulatedisplacement!(
    node_edge_y,
    nexty::Base.RefValue,
    node_w::AbstractVector{<:Real},
    cladewisedict::Dict,
    net::HybridNetwork,
    nidx::NetIndex,
    lsatree::Bool, # then usedirecthybridline = !fulltree
    fulltree::Bool,
    majorcurved::Bool,
    ymin::Real,
    ymax::Real,
)
    node_y, node_yB, node_yE, edge_yB, edge_yE = node_edge_y
    fill!(node_y, NaN)  # NaN to mean: not computed yet
    fill!(node_yB, 0.0); fill!(node_yE, 0.0) # re-initialize
    fill!(edge_yB, 0.0); fill!(edge_yE, 0.0)
    nexty[] = ymax
    leafYcoordinates_cladewiseorder!(node_edge_y, nexty,
        cladewisedict, net, fulltree)
    internalYcoordinates!((node_y, node_yB, node_yE), node_w, edge_yB,
        net, nidx, !fulltree, majorcurved, ymin, ymax)
    return reticulatedisplacement(node_y, edge_yB, net, nidx, lsatree, fulltree)
end

"""
    exhaustive_search_ordering!(
        children_best::Vector{Tuple{Int,Bool}},
        cladewise_node2children::Dict,
        best_rd::Real,
        ni::Int,
        costRD!::Function,
        children_cache::Vector{Tuple{Int,Bool}})

Exhaustive search of the best permutation of node `ni`'s children:
to minimize the cost calculated by `costRD!`, e.g. the
reticulation displacement by [`setY_reticulatedisplacement!`](@ref).
This order of children is stored in vector `cladewise_node2children[ni]`.
- `best_rd` should be the score of the current ordering, prior to the search.
- `ni` is the parent node index, in the network's node vector. Here,
  "parent" and "children" is in the traversal tree, which may differ from the
  network's major tree. The topology of this traversal tree is encoded in
  `cladewise_node2children`.
- `children_cache` is modified in place: should come from a copy
  (not just a binding to the same vector). Similarly for `children_best`.

Result:
- Output: best score found, equal to `best_rd` if no permutation improves on it
  or a smaller (better) value otherwise.
- The first 2 arguments are modified in place. At the end:
  * `children_best` stores the children vector, in the order with the best score
  * `cladewise_node2children[ni]` stores the best children vector.
"""
function exhaustive_search_ordering!(
    children_best::Vector{Tuple{Int,Bool}},
    cladewise_node2children::Dict,
    best_rd::Real,
    ni::Int,
    costRD!::Function,
    children_cache::Vector{Tuple{Int,Bool}},
)
    copy!(children_best,  cladewise_node2children[ni]) # resizes children_best
    copy!(children_cache, cladewise_node2children[ni])
    for candidate in Combinatorics.permutations(children_cache)
        # lazy iterator: *no* allocation of vector of size factorial(nchildren)
        cladewise_node2children[ni] .= candidate
        rd = costRD!()
        if rd < best_rd
            best_rd = rd
            children_best .= candidate
        end
    end
    # the last one tried may not be best
    cladewise_node2children[ni] .= children_best
    return best_rd
end

"""
    heuristic_search_ordering!(
        children_best::Vector{Tuple{Int,Bool}},
        cladewise_node2children::Dict,
        best_rd::Real,
        ni::Int,
        costRD!::Function,
        children_cache::Vector{Tuple{Int,Bool}},
        maxpasses::Int=50)

Similar to [`exhaustive_search_ordering!`](@ref) but heuristic, not evaluating
all permutations of the `k` children of node `ni`. Hill climbing search
starting from the current order `cladewise_node2children[ni]`,
using 3 types of moves: for each pair of :
- relocations: for positions `i≠j`, take the `i`th child (at position `i`)
  and relocate it to be the `j`th (at position `j`).
  Relocating child `i` to be at `i+1` is equivalent to
  relocating child `i+1` to be at position `i`.
  There are about `k²` relocations to evaluate (for each fixed current order).
- swaps: for positions `j>i+1`, swap the children at positions `i` and `j`.
  Cases `j<i` and `j=i+1` are skipped because swaps are symmetric,
  and swapping `i,i+1` is the same as relocating `i` to be at `i+1`.
  There are about `k²/2` swaps to evaluate.
- subblock permutations: for each set of 4 consecutive children at positions
  `i,i+1,i+2,i+3`, evaluate all permutations of these 4 children
  not already considered by relocations and swaps. There are about `11k` such
  permutations to evaluate (11 = 4! - 13 relocations and swaps).

A move is kept if it decreases the reticulate displacement `costRD!`.
A full pass iterates over the 3 types of moves for all `i` and `j`.
Multiple moves can be accepted within one pass. Passes are repeated
until a full pass yields no improvement, or until `maxpasses` are done.

This approach is actually exhaustive for nodes with up to 4 children
(2-3 from relocations & swaps, and 4 from permutations of size-4 subblocks).

Input:
- `best_rd` should be the score of the current ordering, prior to the search.
- `children_best` is modified in place: should come from a copy
  (not just a binding to the same vector). Similarly for `children_cache`.

Result:
- Output: best score found, equal to `best_rd` if no permutation improves on it
  or a smaller (better) value otherwise.
- The first 2 arguments are modified in place. At the end:
  * `children_best` stores the children vector, in the order with the best score
  * `cladewise_node2children[ni]` stores the best children vector.
"""
function heuristic_search_ordering!(
    children_best::Vector{Tuple{Int,Bool}},
    cladewise_node2children::Dict,
    best_rd::Real,
    ni::Int,
    costRD!::Function,
    children_cache::Vector{Tuple{Int,Bool}},
    maxpasses::Int=50,
)
    current = cladewise_node2children[ni] # not a copy: used by costRD!
    k = length(current)
    copy!(children_best, current)         # resizes children_best
    k>=4 && resize!(children_cache, 4)
    for _ in 1:maxpasses
        improved = false
        for i in 1:k, j in 1:k
            i == j && continue
            for isrelocation in (true, false)
                if isrelocation # skip i → i+1: same as i+1 → i
                    j == i+1 && continue
                    child = current[i]
                    deleteat!(current, i)
                    insert!(current, j, child)
                else # skip j<i because swapping (i,j) equivalent to (j,i)
                    j > i+1 || continue
                    current[i], current[j] = current[j], current[i]
                end
                rd = costRD!()
                if rd < best_rd
                    best_rd = rd
                    children_best .= current
                    improved = true
                else
                    current .= children_best # undo the move
                end
            end
        end
        for i in 1:(k-3) # empty loop if k<4
            improved4 = false
            itr = zip(i:(i+3), 1:4)
            for (j1,j2) in itr
                children_cache[j2] = current[j1]
            end
            for p4 in permutations4remaining
                for (j1,j2) in itr
                    current[j1] = children_cache[p4[j2]]
                end
                rd = costRD!()
                if rd < best_rd
                    best_rd = rd
                    children_best .= current
                    improved4 = true
                end # otherwise: move not undone bc 'current' reset at same i:(i+3)
            end
            if !improved4
                current .= children_best # undo last permutation
            else
                improved = true
            end
        end
        improved || break # full pass without improvement: stop
    end
    ## not needed below: because non-improving moves are undone
    # cladewise_node2children[ni] .= children_best
    return best_rd
end
# permutations of size 4, not already done by relocations and swaps
const permutations4remaining = [(4,1,3,2), (4,2,1,3), (4,3,1,2), (4,3,2,1),
  (2,4,1,3), (2,4,3,1), (3,4,1,2), (3,4,2,1),  (2,1,4,3), (3,1,4,2), (3,2,4,1)]

"""
    optimize_reticulate_ordering!(node_edge_y, nexty, node_w,
        cladewise_node2children, net, nidx, style, majorcurved, ymin, ymax,
        maxexhaustive)

Search, at each internal node, for an ordering of children
(to be displayed top-to-bottom, say)
that minimizes the reticulate displacement of the resulting network drawing.
See [`reticulatedisplacement`](@ref).

Trying every joint combination of sibling orders across all nodes at once is
combinatorially infeasible. Here, a greedy heuristic is used instead, which
is not guaranteed to find a global optimum.
Nodes are considered in preorder in `net`.
Below, a node's "children" are its children in the traversal tree encoded by
`cladewise_node2children`. Under the :lsatree style, this is *the LSA tree*,
which is not necessarily displayed in `net`.
For node `net.node[ni]`, these children are given in `cladewise_node2children[ni]`.

For each node with more than 1 child (in the traversal tree), the function tries
permutations of *that node's* children only, recomputes the associated
full set of y-coordinates and the resulting reticulate displacement
(holding all other nodes' children orders fixed),
and keeps a permutation that yields the lowest reticulate displacement
before moving on to the next node.
- If the node has at most `maxexhaustive` children,
  all permutations are evaluated with [`exhaustive_search_ordering!`](@ref).
- Otherwise, the heuristic [`heuristic_search_ordering!`](@ref) is used,
  starting from the current order. This heuristic is in fact exhaustive
  for nodes with up to 4 children, so values of `maxexhaustive` ≤ 4 are
  equivalent to a value of 4.

`cladewise_node2children` should be a dictionary, as built by
[`prepare_cladewiseorder`](@ref).

Output: reticulate displacement of the final ordering.  
The first 2 arguments are modified in place, and their final values
correspond to the best ordering found.
"""
function optimize_reticulate_ordering!(
    node_edge_y,
    nexty::Base.RefValue,
    node_w::AbstractVector{<:Real}, # independent of ordering
    cladewise_node2children::Dict,
    net::HybridNetwork,
    nidx::NetIndex,
    style::Symbol,
    majorcurved::Bool,
    ymin::Real,
    ymax::Real,
    maxexhaustive::Real,
)
    costRD!() = setY_reticulatedisplacement!(node_edge_y, nexty, node_w,
        cladewise_node2children, net, nidx, style == :lsatree, style == :fulltree,
        majorcurved, ymin, ymax)
    best_rd = costRD!()
    best_rd == 0 && return best_rd # tree case: frequent
    children_cache = Tuple{Int,Bool}[] # to re-use memory for shallow copies
    children_best  = Tuple{Int,Bool}[]
    # the current heuristic is exhaustive at a node with ≤ 4 children.
    # favor calling exhaustive_search_ordering for these nodes:
    maxexhaustive = max(maxexhaustive, 4)
    # optimize order at every LSA node, processed in pre-order
    for ni in nidx.preorder2idx
        haskey(cladewise_node2children, ni) || continue
        nchildren = length(cladewise_node2children[ni])
        nchildren > 1 || continue
        if nchildren > maxexhaustive
            best_rd = heuristic_search_ordering!(children_best,
              cladewise_node2children, best_rd, ni, costRD!, children_cache)
        else
            best_rd = exhaustive_search_ordering!(children_best,
              cladewise_node2children, best_rd, ni, costRD!, children_cache)
        end
    end
    # call costRD! one last time to set y coordinates to their best value,
    #      and replace those from the last candidate ordering that was tried
    return costRD!()
end
