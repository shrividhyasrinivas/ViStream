import asyncio
from typing import Optional


NLLB_CODES = {
    "ta": "tam_Taml",
    "hi": "hin_Deva",
    "en": "eng_Latn",
}


class TranslatorService:
    def __init__(self) -> None:
        self._tokenizer: Optional[object] = None
        self._model: Optional[object] = None
        self._lock = asyncio.Lock()

    async def _load(self):
        async with self._lock:
            if self._tokenizer is not None and self._model is not None:
                return self._tokenizer, self._model
            try:
                from transformers import AutoModelForSeq2SeqLM, AutoTokenizer
            except ImportError as exc:
                raise RuntimeError("transformers is not installed. Run pip install -r backend/requirements.txt.") from exc

            def load():
                model_name = "facebook/nllb-200-distilled-600M"
                tokenizer = AutoTokenizer.from_pretrained(model_name)
                model = AutoModelForSeq2SeqLM.from_pretrained(model_name)
                return tokenizer, model

            self._tokenizer, self._model = await asyncio.to_thread(load)
            return self._tokenizer, self._model

    async def translate(self, text: str, target_language: str, source_language: str = "en") -> str:
        if target_language not in NLLB_CODES:
            raise RuntimeError("Unsupported translation language.")
        if source_language == target_language:
            return text
        tokenizer, model = await self._load()

        def chunks(value: str, size: int = 1200):
            words = value.split()
            current = []
            length = 0
            for word in words:
                length += len(word) + 1
                current.append(word)
                if length >= size:
                    yield " ".join(current)
                    current = []
                    length = 0
            if current:
                yield " ".join(current)

        def run() -> str:
            translated_parts = []
            tokenizer.src_lang = NLLB_CODES.get(source_language, "eng_Latn")
            forced_bos_token_id = tokenizer.convert_tokens_to_ids(NLLB_CODES[target_language])
            for part in chunks(text):
                inputs = tokenizer(part, return_tensors="pt", truncation=True, max_length=1024)
                generated = model.generate(
                    **inputs,
                    forced_bos_token_id=forced_bos_token_id,
                    num_beams=5,
                    max_length=1024,
                )
                translated_parts.append(tokenizer.batch_decode(generated, skip_special_tokens=True)[0])
            return " ".join(translated_parts)

        return await asyncio.to_thread(run)
