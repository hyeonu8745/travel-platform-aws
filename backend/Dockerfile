FROM node:22-bookworm-slim
ENV NODE_ENV=production
WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

COPY server.js ./
COPY src ./src

# root가 아닌 node 사용자로 실행한다. 업로드 폴더만 쓸 수 있다.
RUN mkdir uploads && chown node:node uploads
USER node

EXPOSE 3000
HEALTHCHECK --interval=5s --timeout=3s --start-period=20s --retries=5 \
  CMD ["node", "-e", "fetch('http://127.0.0.1:3000/health').then(r => process.exit(r.ok ? 0 : 1), () => process.exit(1))"]

# npm을 거치지 않아야 종료 신호(SIGTERM)가 서버에 바로 전달된다.
CMD ["node", "server.js"]
