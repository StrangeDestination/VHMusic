// Server-side KubeJS script: put this file in the SERVER's kubejs/server_scripts/ folder.
//
// The music player mod can no longer play YouTube sources, but it can still list a
// YouTube playlist when you import one in the Music Manager. Every 10 seconds this
// rewrites imported YouTube songs to the matching mp3 in the VHMusic repo (the files
// there are named by YouTube video id), so a normal in-game playlist import just works.
const VHMUSIC_BASE = 'https://raw.githubusercontent.com/StrangeDestination/VHMusic/main/music/'

const IMPMusicManager = java('dev.felnull.imp.server.music.MusicManager')
const IMPMusic = java('dev.felnull.imp.music.resource.Music')
const IMPMusicSource = java('dev.felnull.imp.music.resource.MusicSource')

let vhmusicTicks = 0
onEvent('server.tick', event => {
  if (++vhmusicTicks % 200 != 0) return
  let data = IMPMusicManager.getInstance().getSaveData()
  let musics = data.getMusics()
  let all = musics.values().toArray()   // snapshot: we replace entries while looping
  let changed = 0
  for (let i = 0; i < all.length; i++) {
    let m = all[i]
    let src = m.getSource()
    if (('' + src.getLoaderType()) != 'youtube' || src.isLive()) continue
    let link = VHMUSIC_BASE + src.getIdentifier() + '.mp3'
    musics.put(m.getUuid(), new IMPMusic(m.getUuid(), m.getName(), m.getAuthor(),
      new IMPMusicSource('http', link, src.getDuration()), m.getImage(), m.getOwner(), m.getCreateDate()))
    changed++
  }
  if (changed > 0) {
    // Mark the save data dirty; the method name depends on whether KubeJS remaps it.
    try { data.setDirty() } catch (e) { data.m_77762_() }
    console.info('VHMusic: pointed ' + changed + ' YouTube song(s) at the VHMusic repo')
  }
})
