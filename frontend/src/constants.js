// src/constants.js

// 1. 환경 변수에서 서버 주소 가져오기 (없으면 로컬호스트 사용)
const SERVER_URL = import.meta.env.VITE_SERVER_URL || 'http://localhost:3000';

// 2. 가져온 주소를 조합해서 내보내기
export const API_BASE_URL = `${SERVER_URL}/api`;
export const SOCKET_BASE_URL = SERVER_URL;
export const UPLOAD_BASE_URL = `${SERVER_URL}/uploads`;

export const ANNOUNCEMENT_BOARD_ID = 4;

// 3. 구글 맵 키 가져오기
export const GOOGLE_MAPS_API_KEY = import.meta.env.VITE_GOOGLE_MAPS_API_KEY || '';
export const GOOGLE_MAPS_LIBRARIES = ['places'];
