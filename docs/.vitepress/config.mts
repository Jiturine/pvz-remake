import { defineConfig } from 'vitepress'

export default defineConfig({
  base: '/pvz-remake/',
  lang: 'zh-CN',
  title: 'pvz-remake 开发者文档',
  description: '项目架构、系统说明与开发指南',
  srcDir: './wiki',
  outDir: '../tmp/vitepress/dist',
  cacheDir: '../tmp/vitepress/cache',
  themeConfig: {
    nav: [
      { text: '首页', link: '/' },
      { text: '植物', link: '/plants/' },
      { text: '僵尸', link: '/zombies/' }
    ],
    sidebar: [
      {
        text: '开始阅读',
        items: [
          { text: '文档首页', link: '/' }
        ]
      },
      {
        text: '基础系统',
        items: [
          { text: '项目架构', link: '/systems/architecture' },
          { text: '实体与组件', link: '/systems/entity-components' },
          { text: '内容注册', link: '/systems/content-registration' }
        ]
      },
      { text: '植物', items: [{ text: '植物索引', link: '/plants/' }] },
      { text: '僵尸', items: [{ text: '僵尸索引', link: '/zombies/' }] }
    ],
    search: { provider: 'local' },
    outline: { level: [2, 3], label: '本页目录' },
    docFooter: { prev: '上一页', next: '下一页' },
    sidebarMenuLabel: '目录',
    returnToTopLabel: '返回顶部',
    darkModeSwitchLabel: '外观'
  }
})
