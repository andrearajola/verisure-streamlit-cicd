"""Qué ve cada usuario - FINANCE (restricted caller's rights).

The app reads with the role of the person who opens it: each viewer sees only what their own
role can see (row access and masking policies apply per viewer).
"""
import streamlit as st

st.set_page_config(page_title="Qué ve cada usuario", layout="wide")
# Caller's rights: open at the top of the script (the viewer token lasts only 2 minutes)
callers = st.connection("snowflake-callers-rights")


@st.cache_data(ttl=60, scope="session")
def load_identity():
    return callers.query("SELECT CURRENT_USER() AS usuario, CURRENT_ROLE() AS rol")


@st.cache_data(ttl=600, scope="session")
def load_sales():
    return callers.query(
        "SELECT country, SUM(amount) AS amount FROM DB_STREAMLIT.DEMO_DATA.SALES "
        "GROUP BY country ORDER BY amount DESC"
    )


st.title("Qué ve cada usuario")

who = load_identity()
c1, c2 = st.columns(2)
c1.metric("Usuario", str(who["USUARIO"].iloc[0]))
c2.metric("Rol de la sesión", str(who["ROL"].iloc[0]))

st.subheader("Ventas por país (con tus permisos)")
try:
    st.dataframe(load_sales(), hide_index=True, use_container_width=True)
except Exception:
    st.warning("Tu rol no tiene acceso a DB_STREAMLIT.DEMO_DATA.SALES, así que no ves datos. "
               "Es lo esperado con caller's rights: la app usa tus permisos, no los del dueño.")
