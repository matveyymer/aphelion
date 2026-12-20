import Foundation

/// Official public endpoints, not a mirror or a guarantee of stream uptime.
struct MissionMediaLink: Identifiable {
    enum Kind: String, CaseIterable {
        case live, gallery, image, latest, archive
    }

    let kind:Kind
    let provider:String
    let url:URL
    var id:URL {url}

    private static let officialHosts:Set<String> = [
        "www.nasa.gov","eol.jsc.nasa.gov","science.nasa.gov","archive.stsci.edu",
        "www.chandra.cfa.harvard.edu","cxc.harvard.edu","www.esa.int","eas.esac.esa.int",
        "soho.nascom.nasa.gov","cheops.unige.ch","xmm-tools.cosmos.esa.int","nxsa.esac.esa.int", "www.uahirise.org", "pds-rings.seti.org",
        "pds-smallbodies.astro.umd.edu", "wispr.nrl.navy.mil", "psa.esa.int", "data.nasa.gov", "english.www.gov.cn"
    ]

    private static let endpoints:[String:[(Kind,String,String)]] = [
        "iss": [
            (.live,"NASA","https://www.nasa.gov/live/?channel=iss"),
            (.gallery,"NASA Johnson Space Center","https://eol.jsc.nasa.gov/SearchPhotos/")
        ],
        "tiangong": [
            (.gallery,"CMSA / Xinhua · Shenzhou-17 crew","https://english.www.gov.cn/news/202404/20/content_WS66232a23c6d0868f4e8e642b.html")
        ],
        "hubble": [
            (.gallery,"NASA","https://science.nasa.gov/mission/hubble/multimedia/hubble-images/"),
            (.archive,"MAST / STScI","https://archive.stsci.edu/missions-and-data/hst/")
        ],
        "jwst": [
            (.gallery,"NASA","https://science.nasa.gov/mission/webb/multimedia/images/"),
            (.archive,"MAST / STScI","https://archive.stsci.edu/missions-and-data/jwst")
        ],
        "chandra": [
            (.gallery,"Chandra X-ray Center","https://www.chandra.cfa.harvard.edu/photo/index.html"),
            (.archive,"Chandra X-ray Center","https://cxc.harvard.edu/cda/")
        ],
        "tess": [
            (.image,"NASA / MIT / TESS","https://science.nasa.gov/missions/tess/first-light-tess-shares-first-science-image-in-hunt-to-find-new-worlds/"),
            (.archive,"MAST / STScI","https://archive.stsci.edu/missions-and-data/tess/")
        ],
        "euclid": [
            (.gallery,"ESA / Euclid","https://www.esa.int/media/euclid-s-first-deep-dive-into-the-universe"),
            (.archive,"ESA Science Data Centre","https://eas.esac.esa.int/sas/")
        ],
        "soho": [
            (.latest,"NASA / ESA","https://soho.nascom.nasa.gov/data/realtime-images.html"),
            (.archive,"NASA / ESA","https://soho.nascom.nasa.gov/data/archive/")
        ],
        "roman": [
            (.gallery,"NASA","https://science.nasa.gov/mission/roman-space-telescope/first-images/"),
            (.archive,"MAST / STScI","https://archive.stsci.edu/missions-and-data/roman")
        ],
        "cheops": [
            (.image,"ESA / CHEOPS · HD 70843","https://www.esa.int/ESA_Multimedia/Images/2020/02/Cheops_image_of_its_first_target_star"),
            (.archive,"CHEOPS Science Operations Centre","https://cheops.unige.ch/archive_browser/")
        ],
        "mro": [
            (.gallery,"HiRISE / University of Arizona","https://www.uahirise.org/catalog/")
        ],
        "bepi-mpo": [
            (.image,"ESA / JAXA · SIMBIO-SYS","https://www.esa.int/media/first-image-of-mercury-by-bepicolombo-s-science-camera"),
            (.archive,"ESA Planetary Science Archive","https://psa.esa.int/psa/")
        ],
        "bepi-mio": [
            (.archive,"ESA / JAXA Planetary Science Archive","https://psa.esa.int/psa/")
        ],
        "hera": [
            (.image,"ESA / Hera","https://www.esa.int/articles/about-us/directorates/operations/space-safety/hera/hera-closes-in-on-worldlet-in-motion")
        ],
        "osirisapex": [
            (.gallery,"NASA / OSIRIS-APEX","https://science.nasa.gov/gallery/osiris-rex-full-mission-gallery/")
        ],
        "parker": [
            (.gallery,"NASA SPDF / NRL · WISPR","https://data.nasa.gov/dataset/parker-solar-probe-wispr-png-images"),
            (.archive,"U.S. Naval Research Laboratory · WISPR","https://wispr.nrl.navy.mil/wisprdata/")
        ],
        "voyager1": [
            (.gallery,"NASA · Voyager 1 & 2","https://science.nasa.gov/mission/voyager/images-voyager-took/"),
            (.archive,"NASA PDS · Voyager 1 & 2","https://pds-rings.seti.org/voyager/iss/")
        ],
        "voyager2": [
            (.gallery,"NASA · Voyager 1 & 2","https://science.nasa.gov/mission/voyager/images-voyager-took/"),
            (.archive,"NASA PDS · Voyager 1 & 2","https://pds-rings.seti.org/voyager/iss/")
        ],
        "pioneer10": [
            (.image,"NASA · Jupiter","https://science.nasa.gov/resource/pioneer-10-at-jupiter/")
        ],
        "pioneer11": [
            (.image,"NASA · Jupiter","https://science.nasa.gov/image-detail/amf-40d16944-3a46-4ddd-8f0c-e369db2cd3c1/")
        ],
        "newhorizons": [
            (.gallery,"NASA · Pluto","https://science.nasa.gov/gallery/pluto/"),
            (.archive,"NASA PDS · LORRI and other instruments","https://pds-smallbodies.astro.umd.edu/data_sb/missions/newhorizons/")
        ],
        "europaclipper": [
            (.image,"NASA / JPL · E-THEMIS","https://science.nasa.gov/photojournal/nasas-europa-clipper-captures-earth-in-infrared-during-flyby/"),
            (.gallery,"NASA SVS · E-THEMIS","https://science.nasa.gov/svs/europa-clipper-images-from-the-journey-to-europa/")
        ],
        "psychecraft": [
            (.gallery,"NASA / JPL · Multispectral Imager","https://science.nasa.gov/mission/psyche/psyche-multimedia-raw-images/")
        ],
        "lucy": [
            (.image,"NASA / SwRI · L’LORRI","https://science.nasa.gov/svs/lucy-sees-asteroid-dinkinesh-in-detail/"),
            (.archive,"NASA PDS · Lucy","https://pds-smallbodies.astro.umd.edu/data_sb/missions/lucy/")
        ],
        "juice": [
            (.gallery,"ESA / Juice · JANUS","https://www.esa.int/articles/about-us/directorates/science/juice/first-views-from-juice-s-science-camera"),
            (.archive,"ESA Planetary Science Archive","https://psa.esa.int/psa/")
        ],
        "xmmnewton": [
            (.gallery,"XMM-Newton Science Operations Centre","https://xmm-tools.cosmos.esa.int/external/xmm_science/gallery/public/index.php"),
            (.archive,"ESA Science Data Centre","https://nxsa.esac.esa.int/nxsa-web/")
        ]
    ]

    static func sources(for id:String)->[Self] {
        (endpoints[id] ?? []).compactMap { kind,provider,raw in
            guard let url=URL(string:raw),url.scheme=="https",let host=url.host,officialHosts.contains(host),
                  url.user==nil,url.password==nil,url.port==nil else{return nil}
            return Self(kind:kind,provider:provider,url:url)
        }
    }
}
