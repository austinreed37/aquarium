// Generated from Design/Art/Layers by Tools/compile_wardrobe.rb.
// A–D skin, E–H hair, I–L clothing, M onward fixed inks. Dots are transparent.
enum WardrobePixels {
    struct Stamp {
        let x, y, width: Int
        let data: [UInt8]
    }
    static let fixed = [0x587e85, 0x594769, 0xf7ada0, 0xffd477, 0xffefad, 0xfffcf1]
    static let layers: [String: [Stamp]] = [
        "body": [
            Stamp(x:15, y:14, width:12, data:Array("""
            ..CCCCCCCC..
            CCCCCCCCCCC.
            CCCCCCCCCCC.
            CCNNCCCCNNC.
            CCNNCCCCNNC.
            OOCCCCCCCCOO
            CCCCCCCCCCCB
            BBCCCCCCCCB.
            ..BCCCCCCB..
            ...BCCCBB...
            """.utf8.filter { $0 != 10 })),
            Stamp(x:19, y:14, width:10, data:Array("""
            ...CCCCC..
            .CCCCCCCC.
            CCCCCCCCCC
            CCNNCCCNNC
            CCNNCCCNNC
            OOCCCCCCCO
            CCCCCCCCCB
            BCCCCCCCB.
            BCCCCCBB..
            BCCCBB....
            """.utf8.filter { $0 != 10 })),
            Stamp(x:18, y:23, width:4, data:Array("""
            BBBB
            """.utf8.filter { $0 != 10 })),
        ],
        "fins": [
            Stamp(x:10, y:14, width:20, data:Array("""
            MMM.................
            MHGM.............MM.
            .MGF.............HFM
            MGGF.............FM.
            .MFE.............GM.
            ..MM.............MM.
            ....................
            ....................
            ....................
            ....................
            ....................
            ....................
            ....................
            ....................
            ....................
            ..MM................
            ..MJM...............
            ...MJM..............
            ....MIIK............
            .....MMJ............
            """.utf8.filter { $0 != 10 })),
            Stamp(x:10, y:14, width:8, data:Array("""
            MMMM....
            MHGGMM..
            .MHGGF..
            MGGFFE..
            .MFEEM..
            ..MMM...
            ........
            ........
            ........
            ........
            ........
            ........
            ........
            ........
            ........
            ..MM....
            ..MJM...
            ...MJM..
            ....MIIK
            .....MMJ
            """.utf8.filter { $0 != 10 })),
            Stamp(x:10, y:14, width:20, data:Array("""
            MMM.................
            MHGM.............MM.
            .MGF.............HFM
            MGGF.............FM.
            .MFE.............GM.
            ..MM.............MM.
            ....................
            ....................
            ....................
            ....................
            ....................
            ....................
            ....................
            ....................
            ....................
            ..MM................
            ..MJM...............
            ...MJM..............
            ....MIIK............
            .....MMJ............
            """.utf8.filter { $0 != 10 })),
        ],
        "crest": [
            Stamp(x:12, y:4, width:16, data:Array("""
            ..MM.........MM.
            .MHFM.......MGM.
            .MHGFM.MMMMMGFM.
            .MHGGGGHHHHGGFM.
            .MGHHHHHHHHHHGM.
            .MGHHHRRHHHHGGM.
            MGHHRRHHNHHNGFFM
            MGHHHGGHGGGGFFEM
            MGGGGGFFFFFEEEEM
            MFFFEEEMMMMMMEEM
            MFEMM........MMM
            MMM...........MM
            .MM...........M.
            .MM...........M.
            .MM...........M.
            .MM............M
            .MM............M
            ..M...........M.
            ...ME........M..
            ....MF......M...
            """.utf8.filter { $0 != 10 })),
            Stamp(x:12, y:4, width:18, data:Array("""
            ...MM.......MM....
            ..MHFM.....MGM....
            ..MHGFMMMMMGFM....
            .MMHGGGHHHHHGMM...
            .MGHHHHHHHHHHHGM..
            MGHHRRHHHHHHHHGM..
            MGHHRRHHHHNHHNGFM.
            MGHHHGGGGGGGGFFFM.
            MGGGGGGGFFFFEEEEM.
            MGGGGGFFFEEMMMMMM.
            MGGGGGFFEM.....M..
            MGGGGFFM........M.
            MGGGGFM..........M
            MGGGGFM..........M
            MGGGFFM..........M
            .MGFFFM..........M
            .MFFFEM..........M
            ..MFFEM.........M.
            ...MFEM........M..
            ....MFM......MM...
            """.utf8.filter { $0 != 10 })),
            Stamp(x:12, y:4, width:16, data:Array("""
            ..MM.........MM.
            .MHFM.......MGM.
            .MHGFM.MMMMMGFM.
            .MHGGGGHHHHGGFM.
            .MGHHHHHHHHHHGM.
            .MGHHHRRHHHHGGM.
            MGHHRRHHHHHGGFFM
            MGHHHGGHGGGGFFEM
            MGGGGGGGGGGFFFFM
            MGGGGGGGGGGFFFEM
            MGGGGGGGGFFFFFEM
            MGGHHGGGGGFFFFEM
            MGGHHGGGFFFFFFEM
            MGGGGGGFFFFFFEEM
            MFGGGFFFFFFEEEEM
            .MFFFFFFFFEEEEM.
            .MFFEFFFEEEEEEM.
            ..MEEEEEEEEEEM..
            ...MFEEEEEEFM...
            ....MFFFFFFM....
            """.utf8.filter { $0 != 10 })),
        ],
        "bob": [
            Stamp(x:12, y:4, width:16, data:Array("""
            .......MMM......
            .....MMHHHMM....
            ...MMHHHHHHHMM..
            ..MHHHRRHHGGHGM.
            .MHHRRHHGGGGGFFM
            .MHRHHGGGGGGGFFM
            MHHHGGGGGGFGFFEM
            MGMMGGGFFFGFFEEM
            MMRRMGFFFFFEEEEM
            MMRPMEEMMMMMMEEM
            MGMMM........MFM
            MGF...........FM
            MGF...........FM
            MFF...........FM
            MFE...........FM
            MFE............M
            MFE............M
            MGFM..........FM
            .MGFM........MFM
            ..MMMF......M.MM
            """.utf8.filter { $0 != 10 })),
            Stamp(x:12, y:4, width:18, data:Array("""
            .......MMM........
            .....MMHHHMM......
            ...MMHHHHHHHMM....
            ..MHHHRRHHGGHGM...
            .MHHRRHHGGGGGFFM..
            .MHRHHGGGGGGGFFM..
            MHHHGGGGGGFGFFEM..
            MGMMGGGFFFGFFEEM..
            MMRRMGGGFFFFEEEEM.
            MMRPMGFFFEEMMMMMM.
            MGMMGGFFEM.....M..
            MFEGGFFM........M.
            MFEGGFM..........M
            MFEGGFM..........M
            MFEGFFM..........M
            .FEFFFM..........M
            .FEFFEM..........M
            .GEFFEM.........M.
            .GFMFEM........M..
            ..MMMFM......MM...
            """.utf8.filter { $0 != 10 })),
            Stamp(x:12, y:4, width:16, data:Array("""
            .......MMM......
            .....MMHHHMM....
            ...MMHHHHHHHMM..
            ..MHHHRRHHGGHGM.
            .MHHRRHHGGGGGFFM
            .MHRHHGGGGGGGFFM
            MHHHGGGGGGFGFFEM
            MGMMGGGFFFGFFEEM
            MMRRMGGGGGGFFFFM
            MMRPMGGGGGGFFFEM
            MGMMGGGGGFFFFFFM
            MGFHHGGGGGFFFFFM
            MGFHHGGGFFFFFFFM
            MFFGGGGFFFFFFEFM
            MFEGGFFFFFFEEEFM
            MFEFFFFFFFEEEEMM
            MFEFEFFFEEEEEEMM
            MGFMEEEEEEEEEMFM
            .MGFMEEEEEEFM.FM
            ..MMMFFFFFFM..MM
            """.utf8.filter { $0 != 10 })),
        ],
        "braid": [
            Stamp(x:12, y:4, width:16, data:Array("""
            .......MMM......
            ..MMMMMHHHMM....
            .MHHGMHHHHHHMM..
            MHRGFMRRHHGGHGM.
            MHGFFMHHGGGGGFFM
            MGFFEMGGGGGGGFFM
            MMEEMGGGGGFGFFEM
            MMPPMMGFFFGFFEEM
            MMGMGGFFFFFEEEEM
            MHGFMEEMMMMMMEEM
            MMFEM........MMM
            MMGM..........MM
            MGGFM.........M.
            .MEM..........M.
            .MPM..........M.
            .MFM...........M
            .MM............M
            ..M...........M.
            ...ME........M..
            ....MF......M...
            """.utf8.filter { $0 != 10 })),
            Stamp(x:12, y:4, width:18, data:Array("""
            .......MMM........
            ..MMMMMHHHMM......
            .MHHGMHHHHHHMM....
            MHRGFMRRHHGGHGM...
            MHGFFMHHGGGGGFFM..
            MGFFEMGGGGGGGFFM..
            MMEEMGGGGGFGFFEM..
            MMPPMMGFFFGFFEEM..
            MMGMGGGGFFFFEEEEM.
            MHGFMGFFFEEMMMMMM.
            MMFEMGFFEM.....M..
            MMGMGFFM........M.
            MGGFMFM..........M
            MMEMGFM..........M
            MMPMFFM..........M
            .MFMFFM..........M
            .MMFFEM..........M
            ..MFFEM.........M.
            ...MFEM........M..
            ....MFM......MM...
            """.utf8.filter { $0 != 10 })),
            Stamp(x:12, y:4, width:16, data:Array("""
            .......MMM......
            ..MMMMMHHHMM....
            .MHHGMHHHHHHMM..
            MHRGFMRRHHGGHGM.
            MHGFFMHHGGGGGFFM
            MGFFEMGGGGGGGFFM
            MMEEMGGGGGFGFFEM
            MMPPMMGFFFGFFEEM
            MMGMGGGGGGGFFFFM
            MHGFMGGGGGGFFFEM
            MMFEMGGGGFFFFFEM
            MMGMHGGGGGFFFFEM
            MGGFMGGGFFFFFFEM
            MMEMGGGFFFFFFEEM
            MMPMGFFFFFFEEEEM
            .MFMFFFFFFEEEEM.
            .MMFEFFFEEEEEEM.
            ..MEEEEEEEEEEM..
            ...MFEEEEEEFM...
            ....MFFFFFFM....
            """.utf8.filter { $0 != 10 })),
        ],
        "tide": [
            Stamp(x:15, y:24, width:10, data:Array("""
            MKKJCCCCJM
            MLKKPQPKKM
            MKKJCPCJKM
            MBCMCCCMCM
            MCCMCCCMCM
            .MMCCCCCM.
            .MKKCCCBM.
            .MKCCCCBM.
            ..KCCMMCM.
            ..JCM.MCM.
            ..MBM.MBM.
            ..MMM.MMM.
            """.utf8.filter { $0 != 10 })),
            Stamp(x:15, y:24, width:10, data:Array("""
            MKKKJCCCJM
            MLKKKJPQPM
            MKKKJJCPJM
            .MBCMMCCCM
            .MCCMCCCBM
            .MMMCCCCBM
            .MKKCCCBM.
            .MKCCCCBM.
            ..KCCMMCM.
            ..JCM.MCM.
            ..MBM.MBM.
            ..MMM.MMM.
            """.utf8.filter { $0 != 10 })),
            Stamp(x:15, y:24, width:10, data:Array("""
            MKKJJJJJKM
            MLKKKJKKKM
            MKJKKKKJKM
            MBCMKKJMCM
            MCCMKKJMCM
            .MMKKKJIM.
            .MKKKJJIM.
            .MKKJJIIM.
            ..KCCMMCM.
            ..JCM.MCM.
            ..MBM.MBM.
            ..MMM.MMM.
            """.utf8.filter { $0 != 10 })),
        ],
        "slicker": [
            Stamp(x:15, y:24, width:10, data:Array("""
            MKKJCCCCJM
            MLKRRRRKKM
            MLKKJJKKJM
            MBKMKKKMKM
            MCKMKPKMKM
            MKJKKKKKJM
            MLKKKPKKJI
            MKJJJJJJIM
            ..KCCMMCM.
            ..JCM.MCM.
            ..MBM.MBM.
            ..MMM.MMM.
            """.utf8.filter { $0 != 10 })),
            Stamp(x:15, y:24, width:10, data:Array("""
            MKKJCCCCJM
            MLKRRRRKKM
            MLKKJJKKJM
            MBKMKKKMKM
            MCKMKPKMKM
            MKJKKKKKJM
            MLKKKPKKJI
            MKJJJJJJIM
            ..KCCMMCM.
            ..JCM.MCM.
            ..MBM.MBM.
            ..MMM.MMM.
            """.utf8.filter { $0 != 10 })),
            Stamp(x:15, y:24, width:10, data:Array("""
            MKKJCCCCJM
            MLKKRRRKKM
            MLKKKJKKJM
            MBKMJKKJKM
            MCKMKKKJKM
            MKJKKKKKJM
            MLKKKPKKJI
            MKJJJJJJIM
            ..KCCMMCM.
            ..JCM.MCM.
            ..MBM.MBM.
            ..MMM.MMM.
            """.utf8.filter { $0 != 10 })),
        ],
        "courier": [
            Stamp(x:15, y:24, width:10, data:Array("""
            MKKJCCCCJM
            MLKKKRRKKM
            MKKKRRKKJM
            MBKMRKKMCM
            MCKMKKKMCM
            MPPPMKKKJM
            MPQQMKKJJM
            MPPPMJJJIM
            ..KCCMMCM.
            ..JCM.MCM.
            ..MBM.MBM.
            ..MMM.MMM.
            """.utf8.filter { $0 != 10 })),
            Stamp(x:15, y:24, width:10, data:Array("""
            MKKJCCCCJM
            MLKKKRRKKM
            MKKKRRKKJM
            MBKMRKKMCM
            MCKMKKKMCM
            MPPPMKKKJM
            MPQQMKKJJM
            MPPPMJJJIM
            ..KCCMMCM.
            ..JCM.MCM.
            ..MBM.MBM.
            ..MMM.MMM.
            """.utf8.filter { $0 != 10 })),
            Stamp(x:15, y:24, width:10, data:Array("""
            MKKJCCCCJM
            MLKKKRRKKM
            MKKKRRKKJM
            MBKMRKKMCM
            MCKMKKKMCM
            MPPPMKKKJM
            MPQQMKKJJM
            MPPPMJJJIM
            ..KCCMMCM.
            ..JCM.MCM.
            ..MBM.MBM.
            ..MMM.MMM.
            """.utf8.filter { $0 != 10 })),
        ],
    ]
}
